# frozen_string_literal: true

module Gicowarn
  # Decides which pull requests to check and which pairs to test-merge.
  # Only pull requests with the same base branch can conflict with each other.
  class PairPlanner
    def initialize(base_branches: [], include_drafts: false)
      @base_branches = base_branches
      @include_drafts = include_drafts
    end

    def eligible(pull_requests)
      pull_requests.select { |pull_request| eligible?(pull_request) }.sort_by(&:number)
    end

    def pairs(pull_requests)
      eligible(pull_requests).group_by(&:base_branch).values.flat_map { |group| group.combination(2).to_a }
                             .sort_by { |left, right| [left.number, right.number] }
    end

    private

    def eligible?(pull_request)
      return false if pull_request.draft? && !@include_drafts

      @base_branches.empty? || @base_branches.include?(pull_request.base_branch)
    end
  end
end
