# frozen_string_literal: true

RSpec.describe Gicowarn::ActionRun do
  let(:pr1) { build_pull_request(1) }
  let(:pr2) { build_pull_request(2) }
  let(:plan) { Gicowarn::CheckPlan.new(pull_requests: [pr1, pr2], pairs: [[pr1, pr2]]) }
  let(:conflict_result) do
    Gicowarn::ScanResult.new(conflicts: [Gicowarn::Conflict.new(left: pr1, right: pr2, files: ["a.rb"])], failures: [])
  end
  let(:collector) { instance_double(Gicowarn::PullRequestCollector, collect: plan) }
  let(:scanner) { instance_double(Gicowarn::ConflictScanner, scan: conflict_result) }
  let(:comment_sync) { instance_double(Gicowarn::CommentSync, sync: nil) }
  let(:report_writer) { instance_double(Gicowarn::ReportWriter, write: nil) }

  def build_run(comment_sync: self.comment_sync, fail_on_conflict: false)
    described_class.new(collector: collector, scanner: scanner, comment_sync: comment_sync,
                        report_writer: report_writer, fail_on_conflict: fail_on_conflict)
  end

  it "scans the planned pairs, syncs comments and writes the report" do
    build_run.call

    expect(scanner).to have_received(:scan).with([[pr1, pr2]])
    expect(comment_sync).to have_received(:sync).with([pr1, pr2], conflict_result)
    expect(report_writer).to have_received(:write).with(plan, conflict_result)
  end

  it "skips comments when there is no comment sync" do
    expect(build_run(comment_sync: nil).call).to eq(0)
    expect(report_writer).to have_received(:write)
  end

  it "returns 0 with conflicts when fail-on-conflict is off" do
    expect(build_run.call).to eq(0)
  end

  it "returns 1 with conflicts when fail-on-conflict is on" do
    expect(build_run(fail_on_conflict: true).call).to eq(1)
  end

  it "returns 0 without conflicts when fail-on-conflict is on" do
    allow(scanner).to receive(:scan).and_return(Gicowarn::ScanResult.new(conflicts: [], failures: []))

    expect(build_run(fail_on_conflict: true).call).to eq(0)
  end

  describe ".build" do
    let(:config) do
      Gicowarn::ActionConfig.from_env("GICOWARN_GITHUB_TOKEN" => "t", "GITHUB_REPOSITORY" => "acme/app",
                                      "GICOWARN_COMMENT" => comment)
    end

    context "when comments are on" do
      let(:comment) { "true" }

      it "builds a run with a comment sync" do
        expect(described_class.build(config).comment_sync).to be_a(Gicowarn::CommentSync)
      end
    end

    context "when comments are off" do
      let(:comment) { "false" }

      it "builds a run without a comment sync" do
        expect(described_class.build(config).comment_sync).to be_nil
      end
    end
  end
end
