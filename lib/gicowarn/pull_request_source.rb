# frozen_string_literal: true

module Gicowarn
  # Reads open pull requests from the GitHub API.
  class PullRequestSource
    attr_reader :client

    def initialize(client:, repository:)
      @client = client
      @repository = repository
    end

    def open_pull_requests
      client.get_all("/repos/#{@repository}/pulls", state: "open", per_page: 100).map { |item| build(item) }
    end

    private

    def build(item)
      PullRequest.new(
        number: item.fetch("number"),
        title: item.fetch("title"),
        base_branch: item.fetch("base").fetch("ref"),
        head_sha: item.fetch("head").fetch("sha"),
        draft: item.fetch("draft", false) == true,
        url: item.fetch("html_url")
      )
    end
  end
end
