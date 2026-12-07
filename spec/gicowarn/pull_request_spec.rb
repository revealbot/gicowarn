# frozen_string_literal: true

RSpec.describe Gicowarn::PullRequest do
  it "is a draft when draft is true" do
    expect(build_pull_request(1, draft: true)).to be_draft
    expect(build_pull_request(1, draft: false)).not_to be_draft
  end

  it "has a label with the number and the title" do
    expect(build_pull_request(42, title: "Add billing page").label).to eq("#42 Add billing page")
  end
end
