# frozen_string_literal: true

module Gicowarn
  # Helpers to put untrusted text (titles, file names) into Markdown table cells.
  module Markdown
    module_function

    def table_cell(text) = text.to_s.gsub(/\s*[\r\n]+\s*/, " ").gsub("|", "\\|")

    def code(text)
      cell = table_cell(text)
      cell.include?("`") ? "`` #{cell} ``" : "`#{cell}`"
    end
  end
end
