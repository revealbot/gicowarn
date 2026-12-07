# frozen_string_literal: true

module Gicowarn
  PullRequest = Data.define(:number, :title, :base_branch, :head_sha, :draft, :url) do
    def draft? = draft

    def label = "##{number} #{title}"
  end
end
