# frozen_string_literal: true

RSpec.describe Gicowarn::PairChecker do
  describe "with a real git repository" do
    let(:sandbox) { GitSandbox.new(Dir.mktmpdir("gicowarn-spec")) }
    let(:checker) { described_class.new(runner: Gicowarn::CommandRunner.new(chdir: sandbox.path)) }

    before do
      sandbox.init
      sandbox.commit_files("base", "app.rb" => "a\nb\nc\n", "config.yml" => "x\n", "doc.md" => "d\n")
    end

    after { FileUtils.rm_rf(sandbox.path) }

    def branch_commit(name, files)
      sandbox.branch(name)
      sandbox.commit_files(name, files)
    end

    it "reports a clean merge when branches change different files" do
      left = branch_commit("left", "app.rb" => "A\nb\nc\n")
      right = branch_commit("right", "doc.md" => "D\n")

      check = checker.check(left, right)

      expect(check).not_to be_conflict
      expect(check).not_to be_failed
      expect(check.files).to eq([])
    end

    it "reports a clean merge when branches change different lines of one file" do
      left = branch_commit("left", "app.rb" => "A\nb\nc\n")
      right = branch_commit("right", "app.rb" => "a\nb\nC\n")

      expect(checker.check(left, right)).not_to be_conflict
    end

    it "lists every conflicting file" do
      left = branch_commit("left", "app.rb" => "L\nb\nc\n", "config.yml" => "l\n")
      right = branch_commit("right", "app.rb" => "R\nb\nc\n", "config.yml" => "r\n")

      check = checker.check(left, right)

      expect(check).to be_conflict
      expect(check).not_to be_failed
      expect(check.files).to eq(["app.rb", "config.yml"])
    end

    it "reports a modify/delete conflict" do
      left = branch_commit("left", "config.yml" => "l\n")
      right = branch_commit("right", "config.yml" => nil)

      expect(checker.check(left, right).files).to eq(["config.yml"])
    end

    it "reports an add/add conflict for a new file with different content" do
      left = branch_commit("left", "new.rb" => "left\n")
      right = branch_commit("right", "new.rb" => "right\n")

      expect(checker.check(left, right).files).to eq(["new.rb"])
    end

    it "keeps file names with spaces and new lines" do
      odd_name = "dir with space/line\nbreak.txt"
      sandbox.commit_files("odd", odd_name => "o\n")
      left = branch_commit("left", odd_name => "l\n")
      right = branch_commit("right", odd_name => "r\n")

      expect(checker.check(left, right).files).to eq([odd_name])
    end

    it "fails when histories are unrelated" do
      left = branch_commit("left", "app.rb" => "L\nb\nc\n")
      sandbox.orphan("orphan")
      right = sandbox.commit_files("orphan", "other.rb" => "o\n")

      check = checker.check(left, right)

      expect(check).to be_failed
      expect(check).not_to be_conflict
      expect(check.error).to include("unrelated histories")
    end

    it "fails when a ref does not exist, although git exits with 1 as for a conflict" do
      left = branch_commit("left", "app.rb" => "L\nb\nc\n")

      check = checker.check(left, "no-such-ref")

      expect(check).to be_failed
      expect(check.files).to eq([])
      expect(check.error).to include("no-such-ref")
    end
  end

  describe "with a fake runner" do
    let(:runner) { instance_double(Gicowarn::CommandRunner) }
    let(:checker) { described_class.new(runner: runner) }

    it "runs merge-tree in memory with NUL-separated names and without messages" do
      allow(runner).to receive(:run).and_return(Gicowarn::CommandResult.new(stdout: "tree\0", stderr: "", exit_code: 0))

      checker.check("aaa", "bbb")

      expect(runner).to have_received(:run)
        .with("git", "merge-tree", "--write-tree", "--name-only", "--no-messages", "-z", "aaa", "bbb")
    end

    it "uses a generic error message when git writes nothing to stderr" do
      allow(runner).to receive(:run).and_return(Gicowarn::CommandResult.new(stdout: "", stderr: "", exit_code: 129))

      expect(checker.check("a", "b").error).to eq("git merge-tree exited with code 129")
    end

    it "removes duplicate file names" do
      allow(runner).to receive(:run)
        .and_return(Gicowarn::CommandResult.new(stdout: "tree\0a.rb\0a.rb\0b.rb\0", stderr: "", exit_code: 1))

      expect(checker.check("a", "b").files).to eq(["a.rb", "b.rb"])
    end
  end
end
