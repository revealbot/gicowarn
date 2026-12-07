# frozen_string_literal: true

require "json"

module Gicowarn
  # Reports a scan: step outputs, job summary and log lines.
  class ReportWriter
    attr_reader :outputs, :summary_renderer

    def initialize(outputs:, summary_renderer:, log:)
      @outputs = outputs
      @summary_renderer = summary_renderer
      @log = log
    end

    def write(plan, result)
      log_result(plan, result)
      outputs.set("conflict-count", result.conflicts.size)
      outputs.set("report", JSON.generate(result.report))
      outputs.append_summary(
        summary_renderer.render(result, pull_request_count: plan.pull_requests.size, pair_count: plan.pairs.size)
      )
    end

    private

    def log_result(plan, result)
      result.failures.each do |failure|
        @log.warning("Cannot check ##{failure.left.number} and ##{failure.right.number}: #{failure.error}")
      end
      @log.info(totals_line(plan, result))
    end

    def totals_line(plan, result)
      "Checked #{plan.pull_requests.size} pull requests, #{plan.pairs.size} pairs: " \
        "#{result.conflicts.size} conflicting, #{result.failures.size} not checked."
    end
  end
end
