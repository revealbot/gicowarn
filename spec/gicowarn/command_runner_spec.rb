# frozen_string_literal: true

RSpec.describe Gicowarn::CommandRunner do
  subject(:runner) { described_class.new(chdir: Dir.tmpdir) }

  it "returns stdout, stderr and the exit code" do
    result = runner.run("ruby", "-e", "print 'out'; warn 'err'; exit 3")

    expect(result.stdout).to eq("out")
    expect(result.stderr).to eq("err\n")
    expect(result.exit_code).to eq(3)
    expect(result).not_to be_success
  end

  it "is successful when the exit code is zero" do
    expect(runner.run("ruby", "-e", "exit 0")).to be_success
  end

  it "runs the command in the given directory" do
    result = runner.run("ruby", "-e", "print Dir.pwd")

    expect(File.realpath(result.stdout)).to eq(File.realpath(Dir.tmpdir))
  end

  it "sets LC_ALL=C so that the output does not depend on the locale" do
    expect(runner.run("ruby", "-e", "print ENV['LC_ALL']").stdout).to eq("C")
  end

  it "does not use a shell, so arguments are passed as they are" do
    expect(runner.run("ruby", "-e", "print ARGV.first", "a b; echo c").stdout).to eq("a b; echo c")
  end
end
