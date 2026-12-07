# frozen_string_literal: true

RSpec.describe Gicowarn::Markdown do
  describe ".table_cell" do
    it "keeps plain text" do
      expect(described_class.table_cell("Add billing page")).to eq("Add billing page")
    end

    it "escapes pipes" do
      expect(described_class.table_cell("a | b")).to eq("a \\| b")
    end

    it "joins lines with one space" do
      expect(described_class.table_cell("one \r\n  two\nthree")).to eq("one two three")
    end

    it "accepts nil" do
      expect(described_class.table_cell(nil)).to eq("")
    end
  end

  describe ".code" do
    it "wraps text in single backticks" do
      expect(described_class.code("app.rb")).to eq("`app.rb`")
    end

    it "uses double backticks with spaces when the text has a backtick" do
      expect(described_class.code("a`b.rb")).to eq("`` a`b.rb ``")
    end

    it "escapes pipes inside code" do
      expect(described_class.code("a|b.rb")).to eq("`a\\|b.rb`")
    end
  end
end
