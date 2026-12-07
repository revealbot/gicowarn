# frozen_string_literal: true

module Gicowarn
  # Builds the Markdown for the job summary page.
  class SummaryRenderer
    def render(result, pull_request_count:, pair_count:)
      sections = [
        "## gicowarn",
        "Checked #{count(pull_request_count, "open pull request")}, #{count(pair_count, "pair")}.",
        *result_sections(result)
      ]
      "#{sections.join("\n\n")}\n"
    end

    private

    def result_sections(result)
      return ["No conflicts found."] if result.conflicts.empty? && result.failures.empty?

      sections = []
      sections << conflicts_section(result.conflicts) unless result.conflicts.empty?
      sections << failures_section(result.failures) unless result.failures.empty?
      sections
    end

    def conflicts_section(conflicts)
      rows = conflicts.map do |conflict|
        files = conflict.files.map { |file| Markdown.code(file) }.join(", ")
        row(conflict.left, conflict.right, files)
      end
      table("Conflicts", "Files", rows)
    end

    def failures_section(failures)
      rows = failures.map { |failure| row(failure.left, failure.right, Markdown.table_cell(failure.error)) }
      table("Not checked", "Error", rows)
    end

    def table(title, last_column, rows)
      <<~MARKDOWN.chomp
        ### #{title} (#{rows.size})

        | Pull request | Pull request | #{last_column} |
        |---|---|---|
        #{rows.join("\n")}
      MARKDOWN
    end

    def row(left, right, detail)
      "| #{Markdown.table_cell(left.label)} | #{Markdown.table_cell(right.label)} | #{detail} |"
    end

    def count(number, noun) = "#{number} #{noun}#{"s" unless number == 1}"
  end
end
