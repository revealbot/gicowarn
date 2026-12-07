# frozen_string_literal: true

require "securerandom"

module Gicowarn
  # Writes step outputs ($GITHUB_OUTPUT) and the job summary ($GITHUB_STEP_SUMMARY).
  # When a path is nil (for example, on a local run), the write is skipped.
  class ActionOutputs
    def initialize(output_path:, summary_path:, delimiter: "GICOWARN_#{SecureRandom.hex(16)}")
      @output_path = output_path
      @summary_path = summary_path
      @delimiter = delimiter
    end

    def set(name, value)
      text = value.to_s
      raise ArgumentError, "Output #{name} contains the delimiter" if text.lines.map(&:chomp).include?(@delimiter)

      append(@output_path, "#{name}<<#{@delimiter}\n#{text}\n#{@delimiter}\n")
    end

    def append_summary(markdown) = append(@summary_path, markdown)

    private

    def append(path, text)
      return if path.nil?

      File.write(path, text, mode: "a")
    end
  end
end
