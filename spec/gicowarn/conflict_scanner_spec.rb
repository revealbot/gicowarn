# frozen_string_literal: true

RSpec.describe Gicowarn::ConflictScanner do
  let(:checker) { instance_double(Gicowarn::PairChecker) }
  let(:scanner) { described_class.new(checker: checker) }
  let(:pr1) { build_pull_request(1) }
  let(:pr2) { build_pull_request(2) }
  let(:pr3) { build_pull_request(3) }

  def stub_check(left, right, files: [], error: nil)
    allow(checker).to receive(:check).with(left.head_sha, right.head_sha)
                                     .and_return(Gicowarn::MergeCheck.new(files: files, error: error))
  end

  it "returns an empty result when there are no pairs" do
    result = scanner.scan([])

    expect(result.conflicts).to eq([])
    expect(result.failures).to eq([])
    expect(result).not_to be_conflicts
  end

  it "keeps conflicting pairs and drops clean pairs" do
    stub_check(pr1, pr2, files: ["a.rb"])
    stub_check(pr1, pr3)

    result = scanner.scan([[pr1, pr2], [pr1, pr3]])

    expect(result.conflicts).to eq([Gicowarn::Conflict.new(left: pr1, right: pr2, files: ["a.rb"])])
    expect(result).to be_conflicts
  end

  it "collects failures and continues with the next pair" do
    stub_check(pr1, pr2, error: "fatal: refusing to merge unrelated histories")
    stub_check(pr2, pr3, files: ["b.rb"])

    result = scanner.scan([[pr1, pr2], [pr2, pr3]])

    expect(result.failures).to eq([Gicowarn::CheckFailure.new(left: pr1, right: pr2,
                                                              error: "fatal: refusing to merge unrelated histories")])
    expect(result.conflicts.map(&:files)).to eq([["b.rb"]])
  end

  describe Gicowarn::ScanResult do
    let(:conflict12) { Gicowarn::Conflict.new(left: pr1, right: pr2, files: ["a.rb"]) }
    let(:conflict23) { Gicowarn::Conflict.new(left: pr2, right: pr3, files: ["b.rb", "c.rb"]) }
    let(:result) { described_class.new(conflicts: [conflict12, conflict23], failures: []) }

    it "finds the conflicts of one pull request on both sides of a pair" do
      expect(result.conflicts_for(pr1)).to eq([conflict12])
      expect(result.conflicts_for(pr2)).to eq([conflict12, conflict23])
      expect(result.conflicts_for(build_pull_request(9))).to eq([])
    end

    it "builds a report with numbers and files" do
      expect(result.report).to eq(
        [
          { "left" => 1, "right" => 2, "files" => ["a.rb"] },
          { "left" => 2, "right" => 3, "files" => ["b.rb", "c.rb"] }
        ]
      )
    end
  end

  describe Gicowarn::Conflict do
    let(:conflict) { described_class.new(left: pr1, right: pr2, files: ["a.rb"]) }

    it "returns the other pull request of the pair" do
      expect(conflict.other_than(pr1)).to eq(pr2)
      expect(conflict.other_than(pr2)).to eq(pr1)
    end

    it "knows which pull requests it involves" do
      expect(conflict.involves?(pr1)).to be(true)
      expect(conflict.involves?(pr2)).to be(true)
      expect(conflict.involves?(pr3)).to be(false)
    end
  end
end
