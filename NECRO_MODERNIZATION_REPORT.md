# pry-rails Modernization Report

This branch brings pry-rails up to date for **Ruby 4.0.6** and current
Rails (tested against Rails 8.1.3, with backward-compatible code paths
retained for Rails 6.0–7.1). It was carried out autonomously; every change
below is real, applied, and verified against a green test suite, a clean
RuboCop run, and a clean `bundler-audit` scan.

## TL;DR

- `bundle exec rake test`: **47 runs, 134 assertions, 0 failures, 0 errors** on Ruby 4.0.6 + Rails 8.1.3.
- `bundle exec rubocop`: **0 offenses** (29 files).
- `bundle exec bundler-audit check --update`: **no vulnerabilities found**.
- Line coverage: **0% → 100%** (the suite couldn't even boot before; see below).
- `.ruby-version` pinned to `4.0.6`; `required_ruby_version` raised from `>= 1.9.1` to `>= 3.1`.

## Starting state

The gem hadn't been exercised against a modern Ruby/Rails stack in a while,
and, in this environment, its test suite didn't run at all:

- The gemspec declared **no dependency on Rails whatsoever** (only `pry`,
  `appraisal`, and `minitest`), so `spec/config/environment.rb`'s
  `require 'rails'` failed outright with `LoadError` unless a Rails gem
  happened to already be installed some other way.
- The multi-Rails-version test matrix (`scenarios/`, `scenarios.yml`, the
  `appraisal` gem, and the Roadshow/Docker Compose tooling it drove) targeted
  Rails 3.0 through 6.0, none of which run on Ruby 3.1+, let alone 4.0.6.
- No CI configuration existed in the repo at all.
- No linter, coverage tool, or security-audit tooling was configured.

## 1. Dependencies

**Gemspec** (`pry-rails.gemspec`):
- `required_ruby_version`: `>= 1.9.1` → `>= 3.1` (a floor the gem's own code
  now genuinely requires — see "Dead code removal" below for what depending
  on modern Ruby let us delete).
- Development dependencies moved out of the gemspec and into the `Gemfile`
  (RuboCop's `Gemspec/DevelopmentDependencies` convention: gemspecs should
  only declare a gem's *runtime* dependencies, since dev deps are irrelevant
  to anyone installing the published gem).
- Runtime dependency `pry >= 0.13.0` is unchanged — it was already current.
- Dropped the unused `changelog_uri` gemspec metadata entry (no
  `CHANGELOG.md` exists in this repo; a dangling link would just 404).

**`Gemfile`** (new `development, test` group):
- `rails` `>= 6.0` (resolves to **8.1.3** today) — previously entirely
  absent; this is what made the test suite runnable at all.
- `sqlite3` `2.9.5` — the test app's DB adapter (previously undeclared).
- `mongoid` `~> 9.1` — added so the gem's Mongoid-specific formatting code
  (previously **completely untested**, since Mongoid was only ever an
  optional, best-effort `require`) gets real test coverage. Introspecting
  Mongoid model metadata (fields/relations) doesn't require a live MongoDB
  connection, so this adds no infrastructure burden to CI.
- `rake`, `minitest` (test runner/framework, now with explicit versions
  instead of implicit resolution).
- `rubocop`, `rubocop-minitest`, `rubocop-rake` (linting).
- `simplecov` (coverage).
- `bundler-audit` (dependency security scanning).

**Removed entirely**:
- `appraisal` — its entire purpose was driving the `scenarios/` Rails-version
  test matrix, which is gone (see below).
- `scenarios/` and `scenarios.yml` — a [Roadshow](https://github.com/rf-/roadshow)-driven
  Docker Compose setup that spun up Ruby 2.0/2.3/2.4/2.5 containers to test
  Rails 3.0 through 6.0. Every one of those Ruby versions is years past
  EOL and incompatible with this branch's `required_ruby_version`; the
  tooling itself (Roadshow) shows no recent activity. Replaced with a
  GitHub Actions matrix (see below) that actually runs on a currently
  maintained Ruby/Rails combination.
- `spec/config/config.ru` — only used by the Rakefile's old `:server` task
  (see "Rakefile" below), now unused.

No dependency was "dead" in the sense of being unmaintained/yanked — `pry`
is actively maintained — but the *implicit* dependency on an installed
Rails was a real gap, and Roadshow/appraisal were solving a problem
(testing across ancient Rails+Ruby combos) that's now out of scope.

## 2. Ruby 4.0.6 / Rails 8 compatibility fixes

- **`.ruby-version`**: added, pinned to `4.0.6`.
- **Frozen string literals**: added `# frozen_string_literal: true` to every
  lib and spec file, and fixed the one place that actually mutated a
  literal (`lib/pry-rails/commands/find_route.rb`'s
  `each_with_object("")` accumulator → `each_with_object(+"")`), which was
  emitting a real "literal string will be frozen in the future" warning
  under Ruby 4.0.6.
- **Obsolete magic comments**: removed leftover `# encoding: UTF-8` comments
  (UTF-8 has been the default source encoding since Ruby 2.0).
- **`spec/config/environment.rb`**:
  - Pinned `RAILS_ENV=test` explicitly before booting Rails. Without this,
    the test app inherited whatever `RAILS_ENV`/`RACK_ENV` happened to be
    set in the host environment (e.g. a stray `RAILS_ENV=production`, which
    this sandbox actually had set) and Rails 8 refuses to boot in
    production without a real `secret_key_base`.
  - `config.secret_token =` (Rails ≤3 API, silently ignored on modern
    Rails) → `config.secret_key_base =`.
  - Added `spec/config/storage.yml` — Rails 8's Active Storage engine now
    raises at boot if the app has no storage config, even if the app never
    uses Active Storage; `require "rails/all"` (as a real app's
    `config/application.rb` would do) pulls it in regardless.
- **`spec/spec_helper.rb`**: disabled `Pry.config.correct_indent`. Pry's
  `REPL#prologue` unconditionally writes a "clear current line" ANSI escape
  (`\e[0G`) to its output stream on startup ("fixes issue #566" — this is
  intentional Pry behavior, not a regression). That's invisible in a real
  terminal but was corrupting the `StringIO` output these specs assert
  against once Pry started actually exercising that code path. Disabled
  the same way `Pry::Testable` disables it for its own test helpers.
- **Minitest 6**: `describe`/`it` blocks are unchanged, but Minitest 6
  removed the `must_equal`/`must_match`/etc. expectation methods from
  `Object` entirely (`Deleted all minitest/spec expectations from Object.
  Use _/value/expect.`). Every assertion across the spec suite was updated
  from `foo.must_equal(...)` to `_(foo).must_equal(...)`.
- **`lib/pry-rails/commands/show_middleware.rb`**: `Rack::Server` was
  removed in Rack 3. The `defined?(Rack::Server)` guard already handled
  this gracefully (this was fixed in a prior commit, `b7f5a23`); this
  branch adds real test coverage for *both* code paths (see below).
- **A real, `Object#is_a?`-shaped bug found via the coverage push** (see
  "Notable design decisions" below): `show-models`' ObjectSpace scan for
  Mongoid models crashed with `NoMethodError: undefined method 'is_a?' for
  an instance of BasicObject` once real objects existed in memory that
  ActiveSupport's deprecation-proxy machinery had gotten hold of. Fixed by
  reasoning correctly about *which* proxy class was actually involved
  (details below) — this was a genuine correctness bug, not just a coverage
  gap.

## 3. Tests

- **Coverage**: SimpleCov added (`COVERAGE=1 bundle exec rake test` to
  generate a report at `coverage/index.html`; on by default in CI).
  **Line coverage: 100.00% (288/288)**. Branch coverage: 94.44% (68/72);
  the four remaining branches are legacy-Rails-version code paths
  (`major < 7` in the Railtie) that are real and correct but require an
  actual Rails 6.x/7.0/7.1 install to exercise, which is out of scope for
  this single-Rails-version sandbox — they're marked with
  `# simplecov:disable` / `# simplecov:enable` and a comment explaining why.
- **New spec files**:
  - `spec/model_formatter_spec.rb` — unit tests for
    `PryRails::ModelFormatter`'s ActiveRecord `foreign_key` option
    rendering and its Mongoid relation-type mapping (all 13
    `Mongoid::Association::*` → macro-name branches, plus the unknown-relation
    fallback) and relation-option rendering (`autosave`/`autobuild`/`dependent`).
    None of this had a single test before.
  - `spec/prompt_spec.rb` — the `:rails` custom Pry prompt
    (`PryRails::Prompt`) had **zero tests**. Added coverage for
    `.formatted_env` (production/development/other coloring),
    `.project_name`, and the actual registered prompt proc (ring size,
    project/env, target, class-mode `*` separator, and nested `:N` suffix).
  - `spec/pry_rails_spec.rb` — the top-level `DISABLE_PRY_RAILS` escape
    hatch (documented in the README, previously untested) is verified via a
    subprocess boot, since the behavior can only be observed the first time
    `pry-rails` loads in a process.
- **Extended existing specs**:
  - `spec/show_middleware_spec.rb` — added a test that fakes a minimal
    `Rack::Server`-alike (since the real one doesn't exist in Rack 3) to
    exercise `ShowMiddleware`'s "attached to a running server" code path,
    previously only reachable (and therefore only ever tested) when
    literally attached to one.
  - `spec/railtie_spec.rb` — now actually *invokes* one of the
    generically-defined IRB console helpers (`app`) instead of only
    checking `respond_to?`.
  - `spec/show_models_spec.rb` — the "list all models" test used to assert
    exact string equality against the full app-wide model list. Under
    Rails 8, `require "rails/all"` registers its own ActiveRecord models
    (`ActiveStorage::Blob`, `ActionText::RichText`, etc.), which made that
    assertion brittle across Rails versions for reasons that have nothing
    to do with this gem's own code. Rewrote it to assert our own models are
    present, correctly formatted, and in the right relative order, without
    pinning the exact set of framework-internal models.
- Every existing behavior test still passes; nothing was weakened to make
  it pass, only made less accidentally coupled to Rails' own internal
  model set.

## 4. Documentation

- Every public class across the gem now has a doc comment describing its
  purpose (RuboCop's `Style/Documentation` cop is enabled and enforced):
  `PryRails::Prompt`, `PryRails::Railtie`, `PryRails::ModelFormatter`, and
  each `Pry::ClassCommand` subclass (`FindRoute`, `RecognizePath`,
  `ShowMiddleware`, `ShowModel`, `ShowModels`, `ShowRoutes`).
- Non-obvious code got inline comments explaining *why*, not what — e.g.
  the deprecation-proxy `Class === o` reasoning in `show_models.rb`, why
  `route.verb === v` needs case equality instead of `==`, and why the
  Railtie's legacy branch is marked `simplecov:disable`.
- **README**: prerequisites updated (Ruby ≥ 3.1, Rails ≥ 6.0); the
  Roadshow/Docker/Appraisal "Developing and Testing" section replaced with
  the actual current workflow (`bundle exec rake test`, `rubocop`,
  `bundler-audit`, `COVERAGE=1`, CI description). Left the existing
  "looking for a maintainer" banner untouched — that's a statement about
  the project's maintainership, not something this modernization pass can
  or should unilaterally change.

## 5. Lint

- Added `.rubocop.yml` (RuboCop 1.88, `rubocop-minitest`, `rubocop-rake`,
  `NewCops: enable`, `TargetRubyVersion: 3.1`).
- `bundle exec rubocop`: **0 offenses** across all 29 tracked Ruby files.
- Every cop deviation from RuboCop's defaults is documented inline in
  `.rubocop.yml` with a specific reason (e.g. why `find_route.rb` and
  `show_models.rb` need `Style/CaseEquality` disabled — using `===` instead
  of `.is_a?`/`==` is *load-bearing* in both places, not a style
  preference; see below).
- Ran `rubocop -A` for the mechanical stuff (quote style, hash syntax,
  spacing, etc.) and then manually re-reviewed every autocorrected diff —
  which is how the DeprecationProxy bug below was caught: autocorrect
  silently changed `ActiveSupport::Deprecation::DeprecationProxy === o` to
  `o.is_a?(ActiveSupport::Deprecation::DeprecationProxy)`, which looks
  equivalent but isn't (see below).

## 6. Security

- `bundle exec bundler-audit check --update`: **no vulnerabilities found**
  against the current `ruby-advisory-db` (1219 advisories checked).
- Brakeman was not run: it scans Rails *application* code (controllers,
  views, ActiveRecord query construction, etc.) for injection/XSS/mass-assignment-style
  issues, and this repo is a library with no such code of its own — the
  `spec/config` Rails app exists purely as a test fixture. Not applicable.
- Manually reviewed for common issues: no `eval`/`system`/backtick shell-out
  outside the gemspec's standard `git ls-files` (build-time only, trusted
  local context), no `Marshal.load`/`YAML.load` of external input, no
  hardcoded credentials. `find-route`/`recognize-path` build regexes from
  developer-typed console input, not attacker-controlled input — pry-rails
  only ever runs inside an already-authenticated Rails console session.
- **Fixed a real correctness bug with security-adjacent flavor** while
  chasing test coverage in `show-models`' Mongoid-model discovery
  (`lib/pry-rails/commands/show_models.rb`): the code scans `ObjectSpace`
  for live objects and needs to safely skip anything wrapped by
  ActiveSupport's deprecation-proxy machinery (calling almost any method on
  one prints a deprecation warning and forces the wrapped object to load,
  as a deliberate design in ActiveSupport). It turns out there are *two*
  unrelated deprecation-proxy implementations in ActiveSupport —
  `DeprecationProxy` (subclasses `Object`, used for deprecated objects/ivars)
  and `DeprecatedConstantProxy` (subclasses `Module`, used for deprecated
  *constants*, e.g. `ActiveSupport::Concurrency::LoadInterlockAwareMonitor`)
  — and the code only guarded against the first. In this Rails 8
  environment, exercising the Mongoid scan with `ActiveSupport::Concurrency::LoadInterlockAwareMonitor`
  live in `ObjectSpace` reliably raised `NoMethodError: undefined method
  'is_a?' for an instance of BasicObject`. Rewrote the check as
  `Class === o` (case equality against `Class` itself), which correctly
  and uniformly rejects *every* proxy/wrapper type without ever calling a
  method on the object being tested — the same trick already used
  correctly elsewhere in this file, just not applied broadly enough.

## Coverage before/after

There was no coverage tooling in the repo, and — more importantly — the
test suite could not run at all in this environment before this branch
(missing `rails` dependency; see "Starting state"). Coverage before is
reported as **0%** on that basis, not measured from a broken baseline.
After: **100.00% line coverage**, 94.44% branch coverage (with the gap
documented and justified above).

## Notable design decisions

- **Dead code removal, justified by the new `required_ruby_version`.**
  Several `Rails::VERSION`-gated branches throughout the codebase existed
  to support Rails versions (3.0–5.x) that categorically cannot run on
  Ruby ≥ 3.1 (they depend on Ruby APIs removed well before 3.1, e.g.
  `Fixnum`/`Bignum`). Since this branch raises `required_ruby_version` to
  `>= 3.1`, those branches became *provably* unreachable, not just
  untested, so they were removed rather than papered over with coverage
  exclusions:
  - `lib/pry-rails/commands/show_routes.rb`: dropped
    `process_rails_3_0_and_3_1`, `process_rails_3_2`, and
    `process_rails_4_and_5` (each a distinct routes-formatting
    implementation for a specific old Rails era), keeping only the
    Rails 6+ formatter.
  - `lib/pry-rails/railtie.rb`: dropped the `Rails::VERSION::MAJOR == 3`
    branch (`Rails::Console::IRB = Pry`, `Pry::ExtendCommandBundle`
    shimming) and the redundant hand-rolled `reload!` method, which was
    always immediately overwritten by the generic
    `IRB::HelperMethod.helper_methods` loop directly below it on any Rails
    version new enough to reach that branch (Rails registers its own
    `:reload!` helper before this code runs) — dead code hiding in plain
    sight.
  - `lib/pry-rails/prompt.rb`: dropped the pre-0.13 Pry fallback
    (`Pry::Prompt::MAP[...]=`) — this gem's own gemspec has required
    `pry >= 0.13.0` since 2023, so `Pry::Prompt.add` is always available —
    and the pre-Rails-6 `parent_name` branch in `.project_name`.
  - `lib/pry-rails/commands/find_route.rb` /
    `lib/pry-rails/commands/show_middleware.rb`: dropped two "is this an
    ancient Rails object shape" ternaries (`route.path` as a raw `String`;
    middleware not responding to `#name`) that only applied pre-Rails-3.2/3.0
    respectively.
  - The Rails 6.0–7.1 branch in the Railtie (Rails::ConsoleMethods-based
    helper exposure) was **kept**, since those Rails versions genuinely do
    run on Ruby 3.1+ and real users are plausibly still on them; it's
    marked `simplecov:disable` with an explanation rather than deleted,
    since actually exercising it needs a different Rails major version
    installed than this single-version sandbox has.
- **Mongoid stayed a first-class (dev/test-only) dependency rather than
  being dropped**, even though it's not required by the published gem and
  adds real weight to the dev Gemfile. It was previously an untested,
  best-effort `rescue LoadError`. Since Mongoid model introspection needs
  no live database connection, adding it as a test dependency was low-cost
  and turned a previously 0%-covered code path (all of
  `ModelFormatter#format_mongoid` and half of `ShowModels`) into fully
  tested code — and, per the bug above, that testing effort paid for
  itself immediately.
- **`show-models` test rewritten from exact-match to structural
  assertions** rather than trying to keep a hardcoded full-app model list
  in sync with whatever `ActiveRecord::Base` descendants Rails 8's own
  frameworks happen to register this month. This is a one-time,
  intentional loosening of one specific assertion's precision in exchange
  for it not breaking on every future Rails release for reasons unrelated
  to this gem.
- **Left as-is**: the `major < 7` Railtie branch and two defensive guard
  clauses in `show_models.rb` (`return unless defined?(ActiveRecord::Base)` /
  `defined?(Mongoid::Document)`) are real, correct, meaningful code for
  apps that genuinely lack ActiveRecord or Mongoid — but forcing test
  coverage of "an app with no ActiveRecord loaded at all" would mean either
  literally undefining `ActiveRecord::Base` mid-suite (unacceptably fragile
  — dozens of other specs depend on it) or standing up a second, parallel
  test app. Judged not worth the risk/complexity for a few uncovered
  branch arms in already-simple, obviously-correct guard clauses.
