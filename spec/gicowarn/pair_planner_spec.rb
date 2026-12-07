# frozen_string_literal: true

RSpec.describe Gicowarn::PairPlanner do
  def numbers(pairs)
    pairs.map { |left, right| [left.number, right.number] }
  end

  describe "#pairs" do
    it "returns no pairs for zero or one pull request" do
      planner = described_class.new

      expect(planner.pairs([])).to eq([])
      expect(planner.pairs([build_pull_request(1)])).to eq([])
    end

    it "returns every pair once, lower number first, without self pairs" do
      prs = [build_pull_request(3), build_pull_request(1), build_pull_request(2)]

      expect(numbers(described_class.new.pairs(prs))).to eq([[1, 2], [1, 3], [2, 3]])
    end

    it "pairs pull requests only inside the same base branch" do
      prs = [
        build_pull_request(1, base_branch: "main"),
        build_pull_request(2, base_branch: "release"),
        build_pull_request(3, base_branch: "main"),
        build_pull_request(4, base_branch: "release")
      ]

      expect(numbers(described_class.new.pairs(prs))).to eq([[1, 3], [2, 4]])
    end

    it "skips draft pull requests by default" do
      prs = [build_pull_request(1), build_pull_request(2, draft: true), build_pull_request(3)]

      expect(numbers(described_class.new.pairs(prs))).to eq([[1, 3]])
    end

    it "includes draft pull requests when asked" do
      prs = [build_pull_request(1), build_pull_request(2, draft: true)]

      expect(numbers(described_class.new(include_drafts: true).pairs(prs))).to eq([[1, 2]])
    end

    it "checks only the given base branches" do
      prs = [
        build_pull_request(1, base_branch: "main"),
        build_pull_request(2, base_branch: "main"),
        build_pull_request(3, base_branch: "release"),
        build_pull_request(4, base_branch: "release")
      ]

      expect(numbers(described_class.new(base_branches: ["release"]).pairs(prs))).to eq([[3, 4]])
    end
  end

  describe "#eligible" do
    it "returns pull requests that pass the filters, sorted by number" do
      prs = [
        build_pull_request(5),
        build_pull_request(2, draft: true),
        build_pull_request(1, base_branch: "release"),
        build_pull_request(3)
      ]

      expect(described_class.new(base_branches: ["main"]).eligible(prs).map(&:number)).to eq([3, 5])
    end

    it "treats an empty base branch list as all branches" do
      prs = [build_pull_request(1, base_branch: "main"), build_pull_request(2, base_branch: "release")]

      expect(described_class.new(base_branches: []).eligible(prs).map(&:number)).to eq([1, 2])
    end
  end
end
