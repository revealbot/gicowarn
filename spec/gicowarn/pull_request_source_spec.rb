# frozen_string_literal: true

RSpec.describe Gicowarn::PullRequestSource do
  let(:client) { instance_double(Gicowarn::GithubClient) }
  let(:source) { described_class.new(client: client, repository: "acme/app") }
  let(:api_item) do
    {
      "number" => 42,
      "title" => "Add billing page",
      "draft" => true,
      "html_url" => "https://github.com/acme/app/pull/42",
      "base" => { "ref" => "main" },
      "head" => { "sha" => "abc123", "ref" => "billing" }
    }
  end

  it "reads open pull requests with the largest page size" do
    allow(client).to receive(:get_all).and_return([])

    source.open_pull_requests

    expect(client).to have_received(:get_all).with("/repos/acme/app/pulls", state: "open", per_page: 100)
  end

  it "maps API fields to pull requests" do
    allow(client).to receive(:get_all).and_return([api_item])

    expect(source.open_pull_requests).to eq(
      [Gicowarn::PullRequest.new(number: 42, title: "Add billing page", base_branch: "main", head_sha: "abc123",
                                 draft: true, url: "https://github.com/acme/app/pull/42")]
    )
  end

  it "treats a missing draft field as not draft" do
    allow(client).to receive(:get_all).and_return([api_item.except("draft")])

    expect(source.open_pull_requests.first).not_to be_draft
  end
end
