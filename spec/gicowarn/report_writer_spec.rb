# frozen_string_literal: true

RSpec.describe Gicowarn::ReportWriter do
  let(:pr1) { build_pull_request(1) }
  let(:pr2) { build_pull_request(2) }
  let(:pr3) { build_pull_request(3) }
  let(:plan) { Gicowarn::CheckPlan.new(pull_requests: [pr1, pr2, pr3], pairs: [[pr1, pr2], [pr1, pr3], [pr2, pr3]]) }
  let(:result) do
    Gicowarn::ScanResult.new(
      conflicts: [Gicowarn::Conflict.new(left: pr1, right: pr2, files: ["a.rb"])],
      failures: [Gicowarn::CheckFailure.new(left: pr2, right: pr3, error: "boom")]
    )
  end
  let(:outputs) { instance_double(Gicowarn::ActionOutputs, set: nil, append_summary: nil) }
  let(:io) { StringIO.new }
  let(:writer) do
    described_class.new(outputs: outputs, summary_renderer: Gicowarn::SummaryRenderer.new,
                        log: Gicowarn::WorkflowLog.new(io: io))
  end

  it "writes the outputs" do
    writer.write(plan, result)

    expect(outputs).to have_received(:set).with("conflict-count", 1)
    expect(outputs).to have_received(:set).with("report", '[{"left":1,"right":2,"files":["a.rb"]}]')
  end

  it "writes the job summary" do
    writer.write(plan, result)

    expect(outputs).to have_received(:append_summary).with(a_string_including("Checked 3 open pull requests, 3 pairs."))
  end

  it "logs failures as warnings and a total line" do
    writer.write(plan, result)

    expect(io.string).to eq(
      "::warning::Cannot check #2 and #3: boom\n" \
      "Checked 3 pull requests, 3 pairs: 1 conflicting, 1 not checked.\n"
    )
  end
end
