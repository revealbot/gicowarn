# frozen_string_literal: true

RSpec.describe Gicowarn::CommentPublisher do
  let(:client) { instance_double(Gicowarn::GithubClient, post: {}, patch: {}, delete: nil) }
  let(:publisher) { described_class.new(client: client, repository: "acme/app") }
  let(:pr) { build_pull_request(7) }
  let(:body) { "<!-- gicowarn -->\nnew text\n" }
  let(:other_comment) { { "id" => 1, "body" => "LGTM" } }

  def stub_comments(*comments)
    allow(client).to receive(:get_all).with("/repos/acme/app/issues/7/comments", per_page: 100).and_return(comments)
  end

  it "creates a comment when there are conflicts and no comment yet" do
    stub_comments(other_comment)

    expect(publisher.publish(pr, body)).to eq(:created)
    expect(client).to have_received(:post).with("/repos/acme/app/issues/7/comments", body: body)
  end

  it "updates the comment when the text changed" do
    stub_comments(other_comment, { "id" => 9, "body" => "<!-- gicowarn -->\nold text\n" })

    expect(publisher.publish(pr, body)).to eq(:updated)
    expect(client).to have_received(:patch).with("/repos/acme/app/issues/comments/9", body: body)
  end

  it "does nothing when the text is the same" do
    stub_comments({ "id" => 9, "body" => body })

    expect(publisher.publish(pr, body)).to eq(:unchanged)
    expect(client).not_to have_received(:patch)
    expect(client).not_to have_received(:post)
  end

  it "deletes the comment when the conflicts are gone" do
    stub_comments(other_comment, { "id" => 9, "body" => "<!-- gicowarn -->\nold text\n" })

    expect(publisher.publish(pr, nil)).to eq(:deleted)
    expect(client).to have_received(:delete).with("/repos/acme/app/issues/comments/9")
  end

  it "does nothing when there are no conflicts and no comment" do
    stub_comments(other_comment)

    expect(publisher.publish(pr, nil)).to eq(:none)
    expect(client).not_to have_received(:delete)
  end

  it "keeps one comment and deletes duplicates from earlier runs" do
    stub_comments({ "id" => 9, "body" => body }, { "id" => 10, "body" => "<!-- gicowarn -->\nold\n" })

    expect(publisher.publish(pr, body)).to eq(:unchanged)
    expect(client).to have_received(:delete).with("/repos/acme/app/issues/comments/10")
    expect(client).not_to have_received(:delete).with("/repos/acme/app/issues/comments/9")
  end

  it "ignores comments that only mention the marker later in the text" do
    stub_comments({ "id" => 3, "body" => "Why do we have <!-- gicowarn --> here?" })

    expect(publisher.publish(pr, nil)).to eq(:none)
  end

  it "accepts a null comment body from the API" do
    stub_comments({ "id" => 3, "body" => nil })

    expect(publisher.publish(pr, nil)).to eq(:none)
  end
end
