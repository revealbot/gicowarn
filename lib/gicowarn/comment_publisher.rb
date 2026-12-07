# frozen_string_literal: true

module Gicowarn
  # Keeps exactly one gicowarn comment on a pull request: creates, updates or deletes it.
  # A comment belongs to gicowarn when its body starts with CommentRenderer::MARKER.
  class CommentPublisher
    attr_reader :client

    def initialize(client:, repository:)
      @client = client
      @repository = repository
    end

    # Returns :created, :updated, :unchanged, :deleted or :none.
    def publish(pull_request, body)
      own, *duplicates = own_comments(pull_request)
      duplicates.each { |comment| delete_comment(comment) }

      if body.nil?
        remove(own)
      elsif own.nil?
        create(pull_request, body)
      else
        update(own, body)
      end
    end

    private

    def own_comments(pull_request)
      client.get_all("/repos/#{@repository}/issues/#{pull_request.number}/comments", per_page: 100)
            .select { |comment| comment["body"].to_s.start_with?(CommentRenderer::MARKER) }
    end

    def remove(comment)
      return :none if comment.nil?

      delete_comment(comment)
      :deleted
    end

    def create(pull_request, body)
      client.post("/repos/#{@repository}/issues/#{pull_request.number}/comments", body: body)
      :created
    end

    def update(comment, body)
      return :unchanged if comment["body"] == body

      client.patch(comment_path(comment), body: body)
      :updated
    end

    def delete_comment(comment) = client.delete(comment_path(comment))

    def comment_path(comment) = "/repos/#{@repository}/issues/comments/#{comment.fetch("id")}"
  end
end
