# frozen_string_literal: true

module Gicowarn
  ActionConfig = Data.define(
    :token, :repository, :api_url, :base_branches, :include_drafts, :comment, :fail_on_conflict,
    :output_path, :summary_path
  )

  # Reads the action inputs from the environment. action.yml passes inputs as GICOWARN_* variables.
  class ActionConfig
    class Error < StandardError; end

    DEFAULT_API_URL = "https://api.github.com"
    BOOLEAN_INPUTS = {
      include_drafts: ["GICOWARN_INCLUDE_DRAFTS", "include-drafts", false],
      comment: ["GICOWARN_COMMENT", "comment", true],
      fail_on_conflict: ["GICOWARN_FAIL_ON_CONFLICT", "fail-on-conflict", false]
    }.freeze

    def self.from_env(env)
      new(
        token: required_token(env),
        repository: required_repository(env),
        api_url: present(env["GITHUB_API_URL"]) || DEFAULT_API_URL,
        base_branches: env.fetch("GICOWARN_BASE_BRANCHES", "").split(",").map(&:strip).reject(&:empty?),
        output_path: present(env["GITHUB_OUTPUT"]),
        summary_path: present(env["GITHUB_STEP_SUMMARY"]),
        **boolean_inputs(env)
      )
    end

    def self.required_token(env)
      present(env["GICOWARN_GITHUB_TOKEN"]) || raise(Error, "Input github-token is empty")
    end

    def self.required_repository(env)
      repository = env["GITHUB_REPOSITORY"].to_s
      return repository if repository.match?(%r{\A[^/\s]+/[^/\s]+\z})

      raise Error, "GITHUB_REPOSITORY must look like owner/name, got #{repository.inspect}"
    end

    def self.boolean_inputs(env)
      BOOLEAN_INPUTS.transform_values do |(variable, input_name, default)|
        boolean(env[variable], input_name, default)
      end
    end

    def self.boolean(raw_value, input_name, default)
      value = raw_value.to_s.strip.downcase
      return default if value.empty?
      return value == "true" if %w[true false].include?(value)

      raise Error, "Input #{input_name} must be true or false, got #{raw_value.inspect}"
    end

    def self.present(value) = value.to_s.empty? ? nil : value

    private_class_method :required_token, :required_repository, :boolean_inputs, :boolean, :present

    def inspect = "#<#{self.class.name} repository=#{repository} token=[hidden]>"
    alias to_s inspect
  end
end
