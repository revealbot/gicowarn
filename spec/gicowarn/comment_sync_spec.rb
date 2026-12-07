# frozen_string_literal: true

RSpec.describe Gicowarn::CommentSync do
  let(:pr1) { build_pull_request(1) }
  let(:pr2) { build_pull_request(2) }
  let(:pr3) { build_pull_request(3) }
  let(:result) do
    Gicowarn::ScanResult.new(conflicts: [Gicowarn::Conflict.new(left: pr1, right: pr2, files: ["a.rb"])], failures: [])
  end
  let(:publisher) { instance_double(Gicowarn::CommentPublisher, publish: :created) }
  let(:io) { StringIO.new }
  let(:sync) do
    described_class.new(publisher: publisher, renderer: Gicowarn::CommentRenderer.new,
                        log: Gicowarn::WorkflowLog.new(io: io))
  end

  it "comments on conflicting pull requests and clears the others" do
    sync.sync([pr1, pr2, pr3], result)

    expect(publisher).to have_received(:publish).with(pr1, a_string_including("#2 PR 2"))
    expect(publisher).to have_received(:publish).with(pr2, a_string_including("#1 PR 1"))
    expect(publisher).to have_received(:publish).with(pr3, nil)
  end

  it "warns and continues when one comment cannot be published" do
    allow(publisher).to receive(:publish).with(pr1, anything)
                                         .and_raise(Gicowarn::GithubClient::Error.new("forbidden", status: 403))

    sync.sync([pr1, pr2, pr3], result)

    expect(io.string).to eq("::warning::Cannot update the comment on #1: forbidden\n")
    expect(publisher).to have_received(:publish).with(pr3, nil)
  end
end
