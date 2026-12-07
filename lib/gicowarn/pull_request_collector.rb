# frozen_string_literal: true

module Gicowarn
  CheckPlan = Data.define(:pull_requests, :pairs)

  # Reads open pull requests, keeps the eligible ones, fetches their heads and plans the pairs.
  class PullRequestCollector
    attr_reader :source, :planner, :fetcher

    def initialize(source:, planner:, fetcher:)
      @source = source
      @planner = planner
      @fetcher = fetcher
    end

    def collect
      pull_requests = planner.eligible(source.open_pull_requests)
      fetcher.fetch(pull_requests)
      CheckPlan.new(pull_requests: pull_requests, pairs: planner.pairs(pull_requests))
    end
  end
end
