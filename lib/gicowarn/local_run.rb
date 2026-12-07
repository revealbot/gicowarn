# frozen_string_literal: true

module Gicowarn
  # Checks every pair of the given refs on a local machine and prints a plain text report.
  # Exit codes: 0 = no conflicts, 1 = conflicts, 2 = a pair could not be checked or bad usage.
  class LocalRun
    LABEL_WIDTH = 10
    INDENT = " " * LABEL_WIDTH

    attr_reader :checker

    def initialize(checker:, io: $stdout)
      @checker = checker
      @io = io
    end

    def call(refs)
      refs = refs.uniq
      return usage_error if refs.size < 2

      checks = refs.combination(2).map { |left, right| [left, right, checker.check(left, right)] }
      checks.each { |left, right, check| print_check(left, right, check) }
      print_totals(checks.map(&:last))
    end

    private

    def usage_error
      @io.puts("Give at least two refs, for example: gicowarn --local origin/feature-a origin/feature-b")
      2
    end

    def print_check(left, right, check)
      label, details = if check.failed? then ["ERROR", [check.error]]
                       elsif check.conflict? then ["CONFLICT", check.files]
                       else ["ok", []]
                       end
      @io.puts("#{label.ljust(LABEL_WIDTH)}#{left} <-> #{right}")
      details.each { |line| @io.puts("#{INDENT}#{line}") }
    end

    def print_totals(checks)
      conflict_count = checks.count(&:conflict?)
      failure_count = checks.count(&:failed?)
      @io.puts
      @io.puts(totals_line(conflict_count, failure_count))
      return 2 if failure_count.positive?

      conflict_count.positive? ? 1 : 0
    end

    def totals_line(conflict_count, failure_count)
      return "No conflicts." if conflict_count.zero? && failure_count.zero?

      parts = []
      parts << "#{conflict_count} conflicting #{pairs(conflict_count)}" if conflict_count.positive?
      parts << "#{failure_count} #{pairs(failure_count)} not checked" if failure_count.positive?
      "#{parts.join(", ")}."
    end

    def pairs(count) = count == 1 ? "pair" : "pairs"
  end
end
