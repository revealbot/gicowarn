# frozen_string_literal: true

module Gicowarn
  Conflict = Data.define(:left, :right, :files) do
    def involves?(pull_request) = [left, right].include?(pull_request)

    def other_than(pull_request) = pull_request == left ? right : left
  end

  CheckFailure = Data.define(:left, :right, :error)

  ScanResult = Data.define(:conflicts, :failures) do
    def conflicts? = !conflicts.empty?

    def conflicts_for(pull_request) = conflicts.select { |conflict| conflict.involves?(pull_request) }

    def report
      conflicts.map do |conflict|
        { "left" => conflict.left.number, "right" => conflict.right.number, "files" => conflict.files }
      end
    end
  end

  # Test-merges each pair of pull requests and collects conflicts and failures.
  class ConflictScanner
    attr_reader :checker

    def initialize(checker:)
      @checker = checker
    end

    def scan(pairs)
      checks = pairs.map { |left, right| [left, right, checker.check(left.head_sha, right.head_sha)] }
      ScanResult.new(conflicts: conflicts_from(checks), failures: failures_from(checks))
    end

    private

    # A failed MergeCheck has no files, so it is never a conflict too.
    def conflicts_from(checks)
      checks.filter_map do |left, right, check|
        Conflict.new(left: left, right: right, files: check.files) if check.conflict?
      end
    end

    def failures_from(checks)
      checks.filter_map do |left, right, check|
        CheckFailure.new(left: left, right: right, error: check.error) if check.failed?
      end
    end
  end
end
