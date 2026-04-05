# frozen_string_literal: true

# Lock gem versions for `rake` even when not started with `bundle exec`.
require "bundler/setup"

load File.expand_path("tasks/test.rake", __dir__)

desc "Run Sorbet static type checker"
task :typecheck do
  sh "bundle exec srb tc"
end

task default: :test
