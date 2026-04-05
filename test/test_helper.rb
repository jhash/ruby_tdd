# typed: true
# frozen_string_literal: true

# rubocop:disable Style/OneClassPerFile -- test harness: several small Minitest hooks in one place

# Same gems as Gemfile.lock when tests run via `ruby -e ...` (e.g. Minitest::TestTask)
# without a parent `bundle exec`, so prepends apply to the intended Minitest build.
require "bundler/setup"

require "fileutils"
require "sorbet-runtime"
require "minitest/autorun"
require "minitest/reporters"

module Minitest
  module Reporters
    # Like SpecReporter, but drop Minitest::Spec's synthetic prefix (test_0001_, …).
    class SpecReporterWithoutNumericPrefix < SpecReporter
      protected

      def record_print_status(test)
        test_name = test.name.gsub(/^test_: /, "test:")
        test_name = test_name.sub(/\Atest_\d+_/, "")
        print(pad_test(test_name))
        print_colored_status(test)
        print(format(" (%.2fs)", test.time)) unless test.time.nil?
        puts
      end
    end
  end
end

# Minitest shuffles runnable classes by default, which interleaves nested
# describe blocks (e.g. LRUCache::…) with other files. Sort by suite name so
# SpecReporter output follows stable alphabetical grouping.
module Minitest::SortSuitesByName # rubocop:disable Style/ClassAndModuleChildren
  def __run(reporter, options)
    suites = Minitest::Runnable.runnables.sort_by(&:name)
    parallel, serial = suites.partition do |suite|
      klass = T.cast(suite, T.class_of(Minitest::Runnable))
      klass.test_order == :parallel
    end
    serial.map { |suite| suite.run(reporter, options) } +
      parallel.map { |suite| suite.run(reporter, options) }
  end
end
Minitest.singleton_class.prepend(Minitest::SortSuitesByName)

# Default :random order shuffles methods; spec names use test_0001_, test_0002_, … so we
# sort by that index (not String#sort, which mis-orders test_0010_ before test_0002_).
module Minitest::OrderedSpecRunnableMethods # rubocop:disable Style/ClassAndModuleChildren
  def runnable_methods
    suite = T.cast(self, T.class_of(Minitest::Test))
    return super unless %i[random parallel].include?(suite.test_order)

    methods = suite.methods_matching(/^test_/)
    methods.sort_by do |m|
      seq = m[/\Atest_(\d+)_/, 1]
      [seq ? 0 : 1, seq&.to_i || m]
    end
  end
end
Minitest::Test.singleton_class.prepend(Minitest::OrderedSpecRunnableMethods)

# Ruby LSP / Cursor test runs set ENV["RUBY_LSP_TEST_RUNNER"] and preload their Minitest reporter.
# minitest-reporters' SpecReporter would stack with the default ProgressReporter, producing noisy
# mixed output in the Test Results panel—so skip custom reporters and let the LSP own the stack.
ruby_lsp_minitest =
  !ENV.fetch("RUBY_LSP_TEST_RUNNER", "").empty? ||
  $LOADED_FEATURES.any? { |path| path.include?("ruby_lsp/test_reporters/minitest_reporter") }

unless ruby_lsp_minitest
  # Individual specs, sorted suites/methods, stripped test_NNNN_ prefix (see README).
  Minitest::Reporters.use!(Minitest::Reporters::SpecReporterWithoutNumericPrefix.new)
end

TEST_TMP_ROOT = File.expand_path("tmp", __dir__)

Minitest.after_run do
  FileUtils.rm_rf(TEST_TMP_ROOT) if File.directory?(TEST_TMP_ROOT)
end

# rubocop:enable Style/OneClassPerFile
