# frozen_string_literal: true

module Gicowarn
  # Fetches the head commits of open pull requests. `actions/checkout` does not fetch them.
  # Only the given pull requests are fetched, not all of `refs/pull/*` (that includes closed ones).
  class RefFetcher
    class FetchError < StandardError; end

    DEFAULT_BATCH_SIZE = 100

    attr_reader :runner

    def initialize(runner:, remote: "origin", batch_size: DEFAULT_BATCH_SIZE)
      @runner = runner
      @remote = remote
      @batch_size = batch_size
    end

    def fetch(pull_requests)
      pull_requests.each_slice(@batch_size) do |batch|
        refspecs = batch.map { |pull_request| refspec(pull_request.number) }
        result = runner.run("git", "fetch", "--no-tags", "--quiet", @remote, *refspecs)
        raise FetchError, "git fetch failed: #{result.stderr.strip}" unless result.success?
      end
    end

    private

    def refspec(number) = "+refs/pull/#{number}/head:refs/gicowarn/pull/#{number}"
  end
end
