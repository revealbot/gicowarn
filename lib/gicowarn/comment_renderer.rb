# frozen_string_literal: true

module Gicowarn
  # Builds the Markdown comment for one pull request. The text has no timestamp,
  # so an unchanged result gives the same text and the comment is not edited.
  class CommentRenderer
    MARKER = "<!-- gicowarn -->"
    MAX_FILES = 10

    def render(pull_request, conflicts)
      rows = conflicts.sort_by { |conflict| conflict.other_than(pull_request).number }.map do |conflict|
        "| #{Markdown.table_cell(conflict.other_than(pull_request).label)} | #{files_cell(conflict.files)} |"
      end

      <<~MARKDOWN
        #{MARKER}
        **gicowarn:** this pull request conflicts with other open pull requests.

        | Pull request | Files |
        |---|---|
        #{rows.join("\n")}

        Talk to the authors and agree on the merge order.
      MARKDOWN
    end

    private

    def files_cell(files)
      shown = files.first(MAX_FILES).map { |file| Markdown.code(file) }.join(", ")
      hidden = files.size - MAX_FILES
      hidden.positive? ? "#{shown} and #{hidden} more" : shown
    end
  end
end
