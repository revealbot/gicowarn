# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"

# A throwaway git repository for specs that need real `git merge-tree` results.
class GitSandbox
  attr_reader :path

  def self.open
    Dir.mktmpdir("gicowarn-spec") do |dir|
      sandbox = new(dir)
      sandbox.init
      yield sandbox
    end
  end

  def initialize(path)
    @path = path
  end

  def init
    git("init", "-q", "-b", "main")
    git("config", "user.email", "spec@example.com")
    git("config", "user.name", "Spec")
  end

  # A nil content deletes the file.
  def commit_files(message, files)
    files.each { |name, content| put_file(File.join(path, name), content) }
    git("add", "-A")
    git("commit", "-q", "-m", message)
    sha("HEAD")
  end

  def put_file(full_name, content)
    return File.delete(full_name) if content.nil?

    FileUtils.mkdir_p(File.dirname(full_name))
    File.write(full_name, content)
  end

  def branch(name, from: "main")
    git("switch", "-q", "-c", name, from)
  end

  def orphan(name)
    git("switch", "-q", "--orphan", name)
    git("rm", "-rqf", "--ignore-unmatch", ".")
  end

  def sha(ref)
    git("rev-parse", ref).strip
  end

  def git(*args)
    stdout, stderr, status = Open3.capture3(
      { "LC_ALL" => "C" }, "git", "-c", "core.hooksPath=/dev/null", *args, chdir: path
    )
    raise "git #{args.join(" ")} failed: #{stderr}" unless status.success?

    stdout
  end
end
