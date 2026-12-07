# frozen_string_literal: true

module Gicowarn
  MergeCheck = Data.define(:files, :error) do
    def conflict? = !files.empty?
    def failed? = !error.nil?
  end

  # Test-merges two commits in memory with `git merge-tree` and reports the conflicting files.
  # See docs/adr/0001 for the meaning of each exit code.
  class PairChecker
    CLEAN_EXIT_CODE = 0
    CONFLICT_EXIT_CODE = 1

    attr_reader :runner

    def initialize(runner:)
      @runner = runner
    end

    def check(left_revision, right_revision)
      result = runner.run(
        "git", "merge-tree", "--write-tree", "--name-only", "--no-messages", "-z", left_revision, right_revision
      )
      interpret(result)
    end

    private

    def interpret(result)
      case result.exit_code
      when CLEAN_EXIT_CODE then MergeCheck.new(files: [], error: nil)
      when CONFLICT_EXIT_CODE then interpret_conflict(result)
      else failure(result)
      end
    end

    # A missing ref also exits with 1, but prints no tree id. So an empty stdout means an error.
    def interpret_conflict(result)
      tree_id, *files = result.stdout.split("\0")
      return failure(result) if tree_id.nil? || tree_id.empty?

      MergeCheck.new(files: files.uniq, error: nil)
    end

    def failure(result)
      message = result.stderr.strip
      message = "git merge-tree exited with code #{result.exit_code}" if message.empty?
      MergeCheck.new(files: [], error: message)
    end
  end
end
