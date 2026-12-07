# frozen_string_literal: true

RSpec.describe Gicowarn::SummaryRenderer do
  let(:renderer) { described_class.new }
  let(:pr1) { build_pull_request(1, title: "One") }
  let(:pr2) { build_pull_request(2, title: "Two | more") }

  it "says that there are no conflicts" do
    result = Gicowarn::ScanResult.new(conflicts: [], failures: [])

    expect(renderer.render(result, pull_request_count: 3, pair_count: 3)).to eq(<<~MARKDOWN)
      ## gicowarn

      Checked 3 open pull requests, 3 pairs.

      No conflicts found.
    MARKDOWN
  end

  it "lists conflicting pairs" do
    conflict = Gicowarn::Conflict.new(left: pr1, right: pr2, files: ["a.rb", "b.rb"])
    result = Gicowarn::ScanResult.new(conflicts: [conflict], failures: [])

    expect(renderer.render(result, pull_request_count: 2, pair_count: 1)).to eq(<<~MARKDOWN)
      ## gicowarn

      Checked 2 open pull requests, 1 pair.

      ### Conflicts (1)

      | Pull request | Pull request | Files |
      |---|---|---|
      | #1 One | #2 Two \\| more | `a.rb`, `b.rb` |
    MARKDOWN
  end

  it "lists pairs that could not be checked" do
    failure = Gicowarn::CheckFailure.new(left: pr1, right: pr2, error: "fatal: refusing to merge unrelated histories")
    result = Gicowarn::ScanResult.new(conflicts: [], failures: [failure])

    expect(renderer.render(result, pull_request_count: 2, pair_count: 1)).to include(<<~MARKDOWN)
      ### Not checked (1)

      | Pull request | Pull request | Error |
      |---|---|---|
      | #1 One | #2 Two \\| more | fatal: refusing to merge unrelated histories |
    MARKDOWN
  end

  it "uses singular for one pull request" do
    result = Gicowarn::ScanResult.new(conflicts: [], failures: [])

    expect(renderer.render(result, pull_request_count: 1,
                                   pair_count: 0)).to include("Checked 1 open pull request, 0 pairs.")
  end
end
