# frozen_string_literal: true

module Gicowarn
  # Writes log lines. Warnings and errors use GitHub workflow commands, so they show as annotations.
  class WorkflowLog
    def initialize(io: $stdout)
      @io = io
    end

    def info(message) = @io.puts(message)

    def warning(message) = command("warning", message)

    def error(message) = command("error", message)

    private

    def command(name, message)
      escaped = message.to_s.gsub("%", "%25").gsub("\r", "%0D").gsub("\n", "%0A")
      @io.puts("::#{name}::#{escaped}")
    end
  end
end
