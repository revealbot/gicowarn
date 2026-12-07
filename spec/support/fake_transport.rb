# frozen_string_literal: true

# Records HTTP requests and returns queued responses, in order.
class FakeTransport
  Request = Struct.new(:http_method, :url, :headers, :body, keyword_init: true)

  attr_reader :requests

  def initialize
    @requests = []
    @responses = []
  end

  def respond(status: 200, body: nil, headers: {})
    text = body.nil? || body.is_a?(String) ? body.to_s : JSON.generate(body)
    @responses << Gicowarn::HttpResponse.new(status: status, headers: headers, body: text)
    self
  end

  def call(method:, url:, headers:, body:)
    @requests << Request.new(http_method: method, url: url, headers: headers, body: body)
    @responses.shift || raise("FakeTransport: no response queued for #{method} #{url}")
  end
end
