# frozen_string_literal: true

RSpec.describe Gicowarn::ActionOutputs do
  let(:dir) { Dir.mktmpdir("gicowarn-spec") }
  let(:output_path) { File.join(dir, "output") }
  let(:summary_path) { File.join(dir, "summary") }
  let(:outputs) { described_class.new(output_path: output_path, summary_path: summary_path, delimiter: "EOF_1") }

  after { FileUtils.rm_rf(dir) }

  it "appends outputs in the multi-line format" do
    File.write(output_path, "old=1\n")

    outputs.set("conflict-count", 2)
    outputs.set("report", "[\n]")

    expect(File.read(output_path)).to eq("old=1\nconflict-count<<EOF_1\n2\nEOF_1\nreport<<EOF_1\n[\n]\nEOF_1\n")
  end

  it "appends to the job summary" do
    outputs.append_summary("## one\n")
    outputs.append_summary("## two\n")

    expect(File.read(summary_path)).to eq("## one\n## two\n")
  end

  it "does nothing when the paths are not set (local run)" do
    quiet = described_class.new(output_path: nil, summary_path: nil)

    expect { quiet.set("a", 1) }.not_to raise_error
    expect { quiet.append_summary("x") }.not_to raise_error
    expect(Dir.children(dir)).to eq([])
  end

  it "makes a random delimiter by default" do
    first = described_class.new(output_path: output_path, summary_path: nil)
    first.set("a", "1")

    expect(File.read(output_path)).to match(/\Aa<<GICOWARN_[0-9a-f]{32}\n1\nGICOWARN_[0-9a-f]{32}\n\z/)
  end

  it "refuses a value that contains the delimiter" do
    expect { outputs.set("a", "x\nEOF_1\ny") }.to raise_error(ArgumentError, /delimiter/)
  end
end
