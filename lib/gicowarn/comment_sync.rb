# frozen_string_literal: true

module Gicowarn
  # Brings the gicowarn comment of each checked pull request in line with the scan result.
  # An API error on one pull request is a warning; the other pull requests still get their comments.
  class CommentSync
    attr_reader :publisher, :renderer

    def initialize(publisher:, renderer:, log:)
      @publisher = publisher
      @renderer = renderer
      @log = log
    end

    def sync(pull_requests, result)
      pull_requests.each do |pull_request|
        conflicts = result.conflicts_for(pull_request)
        publisher.publish(pull_request, conflicts.empty? ? nil : renderer.render(pull_request, conflicts))
      rescue GithubClient::Error => e
        @log.warning("Cannot update the comment on ##{pull_request.number}: #{e.message}")
      end
    end
  end
end
