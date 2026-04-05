# frozen_string_literal: true

require "minitest/test_task"

# Rake splits `task[a,b,c]` on commas into separate parameters, so use one slot per path.
module MinitestRake
  module_function

  TEST_PATH_KEYS = [:file, *(2..12).map { |i| :"f#{i}" }].freeze

  def test_target_paths(rake_paths, test_env)
    paths = rake_paths.compact.map { |path| path.to_s.strip }.reject(&:empty?)
    return resolve_path_list(paths) if paths.any?

    resolve_path_list(csv_path_parts(test_env))
  end

  def resolve_path_list(paths)
    return nil if paths.empty?

    paths.flat_map { |path| resolve_one_test_path(path) }.uniq
  end

  def csv_path_parts(csv)
    csv.to_s.strip.split(",").map(&:strip).reject(&:empty?)
  end

  def resolve_one_test_path(path)
    return [path] if File.file?(path)

    under_test = File.join("test", path)
    return [under_test] if File.file?(under_test)

    base = File.basename(path)
    matches = Dir["test/**/#{base}"]
    abort "No test file found for #{path.inspect} (under test/)." if matches.empty?

    matches
  end
end

runner = Minitest::TestTask.create do |t|
  # Child `ruby` does not inherit `bundle exec`; bundler/setup matches Gemfile.lock.
  t.framework = %(require "bundler/setup"; require "test_helper")
end

Rake::Task["test"].clear

desc "Run tests. Paths in brackets: rake \"test[test/a.rb,test/b.rb]\" " \
     "(up to #{MinitestRake::TEST_PATH_KEYS.size}). Or TEST=a.rb,b.rb rake test."
task :test, MinitestRake::TEST_PATH_KEYS do |_t, args|
  rake_paths = MinitestRake::TEST_PATH_KEYS.map { |k| args[k] }
  targets = MinitestRake.test_target_paths(rake_paths, ENV.fetch("TEST", ""))
  globs = targets || runner.test_globs
  ruby runner.make_test_cmd(globs), verbose: runner.verbose
end
