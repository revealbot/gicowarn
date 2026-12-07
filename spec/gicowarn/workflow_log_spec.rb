# frozen_string_literal: true

RSpec.describe Gicowarn::WorkflowLog do
  let(:io) { StringIO.new }
  let(:log) { described_class.new(io: io) }

  it "writes info lines as they are" do
    log.info("Checking 3 pairs")

    expect(io.string).to eq("Checking 3 pairs\n")
  end

  it "writes warnings as workflow commands" do
    log.warning("Cannot check #1 and #2")

    expect(io.string).to eq("::warning::Cannot check #1 and #2\n")
  end

  it "writes errors as workflow commands" do
    log.error("Bad input")

    expect(io.string).to eq("::error::Bad input\n")
  end

  it "escapes percent signs and new lines in commands" do
    log.warning("50%\r\nfatal")

    expect(io.string).to eq("::warning::50%25%0D%0Afatal\n")
  end
end
