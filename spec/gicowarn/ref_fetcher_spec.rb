# frozen_string_literal: true

RSpec.describe Gicowarn::RefFetcher do
  let(:runner) { instance_double(Gicowarn::CommandRunner) }
  let(:ok) { Gicowarn::CommandResult.new(stdout: "", stderr: "", exit_code: 0) }

  before { allow(runner).to receive(:run).and_return(ok) }

  it "does nothing when there are no pull requests" do
    described_class.new(runner: runner).fetch([])

    expect(runner).not_to have_received(:run)
  end

  it "fetches only the heads of the given pull requests" do
    described_class.new(runner: runner).fetch([build_pull_request(7), build_pull_request(12)])

    expect(runner).to have_received(:run).with(
      "git", "fetch", "--no-tags", "--quiet", "origin",
      "+refs/pull/7/head:refs/gicowarn/pull/7", "+refs/pull/12/head:refs/gicowarn/pull/12"
    )
  end

  it "uses the given remote" do
    described_class.new(runner: runner, remote: "upstream").fetch([build_pull_request(1)])

    expect(runner).to have_received(:run).with(
      "git", "fetch", "--no-tags", "--quiet", "upstream", "+refs/pull/1/head:refs/gicowarn/pull/1"
    )
  end

  it "fetches in batches so the command line stays short" do
    prs = (1..5).map { |number| build_pull_request(number) }

    described_class.new(runner: runner, batch_size: 2).fetch(prs)

    expect(runner).to have_received(:run).exactly(3).times
    expect(runner).to have_received(:run).with(
      "git", "fetch", "--no-tags", "--quiet", "origin", "+refs/pull/5/head:refs/gicowarn/pull/5"
    )
  end

  it "raises with the git error when the fetch fails" do
    allow(runner).to receive(:run)
      .and_return(Gicowarn::CommandResult.new(stdout: "", stderr: "fatal: couldn't find remote ref\n", exit_code: 128))

    expect { described_class.new(runner: runner).fetch([build_pull_request(1)]) }
      .to raise_error(Gicowarn::RefFetcher::FetchError, /couldn't find remote ref/)
  end
end
