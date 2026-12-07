# frozen_string_literal: true

module PullRequestFactory
  def build_pull_request(number, base_branch: "main", draft: false, title: "PR #{number}", head_sha: "sha#{number}")
    Gicowarn::PullRequest.new(
      number: number,
      title: title,
      base_branch: base_branch,
      head_sha: head_sha,
      draft: draft,
      url: "https://github.com/acme/app/pull/#{number}"
    )
  end
end

RSpec.configure { |config| config.include PullRequestFactory }
