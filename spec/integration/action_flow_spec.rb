# frozen_string_literal: true

# End-to-end: real git (origin with refs/pull/N/head, a clone, fetch, merge-tree), fake HTTP only.
RSpec.describe "GitHub mode end to end" do # rubocop:disable RSpec/DescribeClass
  let(:origin) { GitSandbox.new(Dir.mktmpdir("gicowarn-origin")) }
  let(:clone_path) { Dir.mktmpdir("gicowarn-clone") }
  let(:output_dir) { Dir.mktmpdir("gicowarn-output") }
  let(:transport) { FakeTransport.new }
  let(:io) { StringIO.new }
  let(:heads) { {} }

  before do
    origin.init
    origin.commit_files("base", "app.rb" => "a\nb\nc\n", "doc.md" => "d\n")
    { 1 => { "app.rb" => "one\nb\nc\n" }, 2 => { "app.rb" => "two\nb\nc\n" }, 3 => { "doc.md" => "three\n" } }
      .each do |number, files|
        origin.branch("feature-#{number}")
        heads[number] = origin.commit_files("feature #{number}", files)
        origin.git("update-ref", "refs/pull/#{number}/head", heads[number])
        origin.git("switch", "-q", "main")
      end
    # Remove the branches, so the clone can see the commits only through refs/pull/N/head.
    (1..3).each { |number| origin.git("branch", "-q", "-D", "feature-#{number}") }
    # file:// forces the normal transport. A plain local path hard-links every object, also unreachable ones.
    GitSandbox.new(clone_path).git("clone", "-q", "file://#{origin.path}", ".")
  end

  def object_in_clone?(sha)
    _out, _err, status = Open3.capture3("git", "cat-file", "-e", "#{sha}^{commit}", chdir: clone_path)
    status.success?
  end

  after { [origin.path, clone_path, output_dir].each { |path| FileUtils.rm_rf(path) } }

  it "starts with a clone that does not have the pull request commits" do
    expect(heads.values.map { |sha| object_in_clone?(sha) }).to eq([false, false, false])
  end

  def api_pull_request(number)
    { "number" => number, "title" => "Feature #{number}", "draft" => false,
      "html_url" => "https://github.com/acme/app/pull/#{number}",
      "base" => { "ref" => "main" }, "head" => { "sha" => heads[number] } }
  end

  def config
    Gicowarn::ActionConfig.from_env(
      "GICOWARN_GITHUB_TOKEN" => "t", "GITHUB_REPOSITORY" => "acme/app",
      "GITHUB_OUTPUT" => File.join(output_dir, "output"), "GITHUB_STEP_SUMMARY" => File.join(output_dir, "summary")
    )
  end

  def run_action
    Gicowarn::ActionRun.build(config, log: Gicowarn::WorkflowLog.new(io: io),
                                      runner: Gicowarn::CommandRunner.new(chdir: clone_path), transport: transport).call
  end

  it "fetches pull request heads, finds the conflict and comments on both sides" do
    transport.respond(body: [1, 2, 3].map { |number| api_pull_request(number) })
             .respond(body: []).respond(status: 201, body: {}) # 1: no comment yet, create one
             .respond(body: []).respond(status: 201, body: {}) # 2: no comment yet, create one
             .respond(body: [])                                # 3: clean, nothing to do

    expect(run_action).to eq(0)

    posts = transport.requests.select { |request| request.http_method == :post }
    expect(posts.map(&:url)).to eq(%w[1 2].map { |n| "https://api.github.com/repos/acme/app/issues/#{n}/comments" })
    expect(JSON.parse(posts.first.body)["body"]).to include("| #2 Feature 2 | `app.rb` |")
    expect(File.read(File.join(output_dir, "output"))).to include('[{"left":1,"right":2,"files":["app.rb"]}]')
  end
end
