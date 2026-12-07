# frozen_string_literal: true

RSpec.describe Gicowarn::ActionConfig do
  let(:env) do
    {
      "GICOWARN_GITHUB_TOKEN" => "token",
      "GITHUB_REPOSITORY" => "acme/app"
    }
  end

  it "uses defaults when only the required values are set" do
    config = described_class.from_env(env)

    expect(config).to have_attributes(
      token: "token", repository: "acme/app", api_url: "https://api.github.com", base_branches: [],
      include_drafts: false, comment: true, fail_on_conflict: false, output_path: nil, summary_path: nil
    )
  end

  it "reads all inputs" do
    config = described_class.from_env(
      env.merge(
        "GITHUB_API_URL" => "https://ghe.example.com/api/v3",
        "GICOWARN_BASE_BRANCHES" => " main, release/1.0 ,,",
        "GICOWARN_INCLUDE_DRAFTS" => "TRUE",
        "GICOWARN_COMMENT" => "false",
        "GICOWARN_FAIL_ON_CONFLICT" => "true",
        "GITHUB_OUTPUT" => "/tmp/out",
        "GITHUB_STEP_SUMMARY" => "/tmp/summary"
      )
    )

    expect(config).to have_attributes(
      api_url: "https://ghe.example.com/api/v3", base_branches: ["main", "release/1.0"], include_drafts: true,
      comment: false, fail_on_conflict: true, output_path: "/tmp/out", summary_path: "/tmp/summary"
    )
  end

  it "uses the default for an empty boolean input" do
    expect(described_class.from_env(env.merge("GICOWARN_COMMENT" => "")).comment).to be(true)
  end

  it "rejects a boolean input that is not true or false" do
    expect { described_class.from_env(env.merge("GICOWARN_COMMENT" => "yes")) }
      .to raise_error(described_class::Error, "Input comment must be true or false, got \"yes\"")
  end

  it "requires a token" do
    expect { described_class.from_env(env.merge("GICOWARN_GITHUB_TOKEN" => "")) }
      .to raise_error(described_class::Error, /github-token/)
  end

  it "requires the repository in owner/name form" do
    expect { described_class.from_env(env.merge("GITHUB_REPOSITORY" => "app")) }
      .to raise_error(described_class::Error, /GITHUB_REPOSITORY/)
  end

  it "does not show the token when inspected" do
    expect(described_class.from_env(env).inspect).not_to include("token\"")
  end
end
