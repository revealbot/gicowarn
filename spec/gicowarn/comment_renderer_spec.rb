# frozen_string_literal: true

RSpec.describe Gicowarn::CommentRenderer do
  let(:renderer) { described_class.new }
  let(:pr1) { build_pull_request(1, title: "Rename user fields") }
  let(:pr2) { build_pull_request(2, title: "Add billing page") }
  let(:pr3) { build_pull_request(3, title: "Fix login") }

  def conflict(left, right, files)
    Gicowarn::Conflict.new(left: left, right: right, files: files)
  end

  it "starts with the hidden marker" do
    body = renderer.render(pr1, [conflict(pr1, pr2, ["a.rb"])])

    expect(body).to start_with("<!-- gicowarn -->\n")
  end

  it "lists the other pull requests and their files" do
    body = renderer.render(pr2, [conflict(pr1, pr2, ["app/models/user.rb", "config/routes.rb"])])

    expect(body).to eq(<<~MARKDOWN)
      <!-- gicowarn -->
      **gicowarn:** this pull request conflicts with other open pull requests.

      | Pull request | Files |
      |---|---|
      | #1 Rename user fields | `app/models/user.rb`, `config/routes.rb` |

      Talk to the authors and agree on the merge order.
    MARKDOWN
  end

  it "sorts rows by the other pull request number" do
    body = renderer.render(pr2, [conflict(pr2, pr3, ["b.rb"]), conflict(pr1, pr2, ["a.rb"])])

    expect(body.index("#1 ")).to be < body.index("#3 ")
  end

  it "escapes table characters in titles and file names" do
    odd = build_pull_request(5, title: "Fix a | b\nand more")

    body = renderer.render(pr1, [conflict(pr1, odd, ["x|y.rb"])])

    expect(body).to include("| #5 Fix a \\| b and more | `x\\|y.rb` |")
  end

  it "shows at most ten files and counts the rest" do
    files = (1..12).map { |index| "file#{index}.rb" }

    body = renderer.render(pr1, [conflict(pr1, pr2, files)])

    expect(body).to include("`file10.rb` and 2 more |")
    expect(body).not_to include("file11.rb")
  end

  it "uses a double backtick code span when a file name has a backtick" do
    body = renderer.render(pr1, [conflict(pr1, pr2, ["we`ird.rb"])])

    expect(body).to include("`` we`ird.rb ``")
  end
end
