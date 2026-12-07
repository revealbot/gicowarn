# frozen_string_literal: true

RSpec.describe Gicowarn::LocalRun do
  let(:checker) { instance_double(Gicowarn::PairChecker) }
  let(:io) { StringIO.new }
  let(:run) { described_class.new(checker: checker, io: io) }

  def stub_check(left, right, files: [], error: nil)
    allow(checker).to receive(:check).with(left, right).and_return(Gicowarn::MergeCheck.new(files: files, error: error))
  end

  it "needs at least two refs" do
    expect(run.call(["only-one"])).to eq(2)
    expect(io.string).to include("Give at least two refs")
  end

  it "checks every pair and returns 0 when all merges are clean" do
    stub_check("a", "b")
    stub_check("a", "c")
    stub_check("b", "c")

    expect(run.call(%w[a b c])).to eq(0)
    expect(io.string).to eq("ok        a <-> b\nok        a <-> c\nok        b <-> c\n\nNo conflicts.\n")
  end

  it "returns 1 and lists files when there is a conflict" do
    stub_check("a", "b", files: ["x.rb", "y.rb"])

    expect(run.call(%w[a b])).to eq(1)
    expect(io.string).to eq("CONFLICT  a <-> b\n          x.rb\n          y.rb\n\n1 conflicting pair.\n")
  end

  it "returns 2 when a pair cannot be checked" do
    stub_check("a", "b", files: ["x.rb"])
    stub_check("a", "c", error: "fatal: bad ref")
    stub_check("b", "c")

    expect(run.call(%w[a b c])).to eq(2)
    expect(io.string).to include("ERROR     a <-> c\n          fatal: bad ref\n")
    expect(io.string).to end_with("1 conflicting pair, 1 pair not checked.\n")
  end

  it "ignores repeated refs" do
    stub_check("a", "b")

    expect(run.call(%w[a b a])).to eq(0)
    expect(checker).to have_received(:check).once
  end
end
