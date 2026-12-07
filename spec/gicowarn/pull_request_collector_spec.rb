# frozen_string_literal: true

RSpec.describe Gicowarn::PullRequestCollector do
  let(:pr1) { build_pull_request(1) }
  let(:pr2) { build_pull_request(2) }
  let(:pr3) { build_pull_request(3, base_branch: "release") }
  let(:draft) { build_pull_request(4, draft: true) }
  let(:source) { instance_double(Gicowarn::PullRequestSource, open_pull_requests: [pr3, draft, pr2, pr1]) }
  let(:fetcher) { instance_double(Gicowarn::RefFetcher, fetch: nil) }
  let(:collector) { described_class.new(source: source, planner: Gicowarn::PairPlanner.new, fetcher: fetcher) }

  it "returns eligible pull requests and their pairs" do
    plan = collector.collect

    expect(plan.pull_requests).to eq([pr1, pr2, pr3])
    expect(plan.pairs).to eq([[pr1, pr2]])
  end

  it "fetches only eligible pull requests" do
    collector.collect

    expect(fetcher).to have_received(:fetch).with([pr1, pr2, pr3])
  end
end
