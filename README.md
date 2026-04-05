# ruby_tdd

Opinionated base setup for plain Ruby projects using [Minitest](https://github.com/minitest/minitest), [minitest-reporters](https://github.com/minitest-reporters/minitest-reporters), and [Sorbet](https://sorbet.org/).

## Setup

```sh
bundle install
```

Use the same Ruby and gems as the lockfile. From the project root, `require "bundler/setup"` runs in `Rakefile`, `tasks/test.rake`, and `test/test_helper.rb` so plain `rake test` and editor-spawned `ruby` processes still resolve this bundle.

## Running tests

### Whole suite

```sh
bundle exec rake test
# or, from this directory with Bundler already configured:
rake test
```

### One or more files

Paths can be rake task arguments (commas break rake’s multi-arg parsing, so use separate bracket slots) or a `TEST` CSV.

```sh
# Bracket form — one path per argument (see tasks/test.rake)
rake "test[test/tamagotchi/dog_test.rb]"
rake "test[test/tamagotchi/dog_test.rb,test/tamagotchi/pet_test.rb]"

# Shorter names resolve under test/
rake "test[tamagotchi/pet_test.rb]"s

# Env form
TEST=tamagotchi/pet_test.rb rake test
TEST=tamagotchi/dog_test.rb,tamagotchi/pet_test.rb rake test
```

## What the CLI output looks like

When tests run **outside** Ruby LSP (e.g. `rake test` in a terminal), `test/test_helper.rb` configures:

- **Suite order**: nested `describe` classes are sorted by name so groups are not shuffled together with other files.
- **Example order**: `it` examples run in `test_0001`, `test_0002`, … order instead of random shuffle.
- **SpecReporter** with the numeric `test_0001_` prefix removed from each line, so lines read like the `it` description text.

**Ruby LSP / Cursor “Run tests”** sets `RUBY_LSP_TEST_RUNNER` and loads its own Minitest integration. In that case `test_helper` **does not** call `Minitest::Reporters.use!`, so you get the compact progress output the Test Results panel expects instead of duplicated suite lines and dots.

## `TEST_TMP_ROOT` in tests

`test/test_helper.rb` defines:

```ruby
TEST_TMP_ROOT = File.expand_path("tmp", __dir__)
```

So it points at `test/tmp/`. An `Minitest.after_run` hook removes that directory when the run finishes—use it for disposable files (fixtures, fake save dirs, etc.).

Example from `test/tamagotchi/pet_test.rb`:

```ruby
let(:tamagotchi_saves_dir) { File.join(TEST_TMP_ROOT, "tamagotchi", "saves") }
```

Every test file should `require "test_helper"` first so `TEST_TMP_ROOT` (and the rest of the harness) is available.

## Static typing with Sorbet

Run the checker:

```sh
bundle exec rake typecheck   # Rakefile task; runs `bundle exec srb tc`
bundle exec srb tc           # same check directly
```

### `test_helper` and Sorbet

- Test files typically start with `require "test_helper"`, which loads `sorbet-runtime` and shared configuration.
- Library and test code can use `sig` / `T.let` / etc. where files are `# typed: true` or stricter.

### Stripping types with [sorbet-eraser](https://github.com/kddnewton/sorbet-eraser)

[sorbet-eraser](https://github.com/kddnewton/sorbet-eraser) removes Sorbet annotations and runtime calls to produce plain Ruby. The tool does not yet support writing to a separate output file in all cases, so treat it as **in-place** on your working tree.

**Safer workflow with git:**

1. Commit or stash a clean state.
2. Run sorbet-eraser only on paths you intend to rewrite (per the project’s README / CLI).
3. Inspect the diff; revert anything wrong with `git checkout -- <paths>` or `git restore`.
4. Keep generated or third-party trees (e.g. `sorbet/rbi/`) out of scope unless you mean to change them.

Do not run eraser on uncommitted work you cannot recover.

## Writing tests

1. Add `require "test_helper"` as the first require in each file under `test/` (after magic comments).
2. Put shared helpers and constants (e.g. `TEST_TMP_ROOT`) in `test/test_helper.rb` or `test/support/`.
3. Prefer `bundle exec` (or this repo’s Bundler hooks) so Minitest and Sorbet match `Gemfile.lock`.
