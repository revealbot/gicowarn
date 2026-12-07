# frozen_string_literal: true

require "open3"

module Gicowarn
  CommandResult = Data.define(:stdout, :stderr, :exit_code) do
    def success? = exit_code.zero?
  end

  # Runs an external command without a shell. LC_ALL=C keeps tool output stable across locales.
  class CommandRunner
    STABLE_LOCALE_ENV = { "LC_ALL" => "C" }.freeze

    def initialize(chdir: Dir.pwd)
      @chdir = chdir
    end

    def run(*argv)
      stdout, stderr, status = Open3.capture3(STABLE_LOCALE_ENV, *argv, chdir: @chdir)
      CommandResult.new(stdout: stdout, stderr: stderr, exit_code: status.exitstatus)
    end
  end
end
