# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Gicowarn
  HttpResponse = Data.define(:status, :headers, :body)

  # Sends HTTP requests with Net::HTTP. Kept apart from GithubClient so tests can use a fake transport.
  class NetHttpTransport
    REQUEST_CLASSES = {
      get: Net::HTTP::Get, post: Net::HTTP::Post, patch: Net::HTTP::Patch, delete: Net::HTTP::Delete
    }.freeze

    def call(method:, url:, headers:, body:)
      uri = URI(url)
      request = build_request(method, uri, headers, body)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") { |http| http.request(request) }
      HttpResponse.new(status: response.code.to_i, headers: response.to_hash.transform_values(&:first),
                       body: response.body.to_s)
    end

    private

    def build_request(method, uri, headers, body)
      request = REQUEST_CLASSES.fetch(method).new(uri)
      headers.each { |name, value| request[name] = value }
      request.body = body if body
      request
    end
  end

  # Minimal GitHub REST client: JSON bodies, pagination with the Link header, errors with status.
  class GithubClient
    class Error < StandardError
      attr_reader :status

      def initialize(message, status:)
        super(message)
        @status = status
      end
    end

    API_VERSION = "2022-11-28"
    NEXT_LINK_PATTERN = /<([^>]+)>;\s*rel="next"/

    attr_reader :transport

    def initialize(token:, api_url: "https://api.github.com", transport: NetHttpTransport.new)
      raise ArgumentError, "GitHub token is empty" if token.to_s.empty?

      @token = token
      @api_url = api_url.chomp("/")
      @transport = transport
    end

    def get_all(path, params = {})
      items = []
      url = build_url(path, params)
      while url
        response = request(:get, url, path)
        items.concat(parse(response.body))
        url = next_page_url(response)
      end
      items
    end

    def post(path, payload) = parse(request(:post, build_url(path), path, payload).body)

    def patch(path, payload) = parse(request(:patch, build_url(path), path, payload).body)

    def delete(path) = parse(request(:delete, build_url(path), path).body)

    def inspect = "#<#{self.class.name} api_url=#{@api_url}>"

    private

    def request(method, url, path, payload = nil)
      body = payload && JSON.generate(payload)
      response = transport.call(method: method, url: url, headers: headers(body), body: body)
      raise_error(method, path, response) unless (200..299).cover?(response.status)

      response
    end

    def headers(body)
      result = {
        "Authorization" => "Bearer #{@token}",
        "Accept" => "application/vnd.github+json",
        "X-GitHub-Api-Version" => API_VERSION,
        "User-Agent" => "gicowarn"
      }
      result["Content-Type"] = "application/json" if body
      result
    end

    def build_url(path, params = {})
      url = "#{@api_url}#{path}"
      params.empty? ? url : "#{url}?#{URI.encode_www_form(params)}"
    end

    def next_page_url(response)
      _name, link = response.headers.find { |name, _value| name.casecmp?("link") }
      match = NEXT_LINK_PATTERN.match(link.to_s)
      match && match[1]
    end

    def parse(body) = body.to_s.strip.empty? ? nil : JSON.parse(body)

    def raise_error(method, path, response)
      detail = begin
        JSON.parse(response.body).fetch("message", "")
      rescue JSON::ParserError, TypeError, NoMethodError
        ""
      end
      message = "GitHub API #{method.to_s.upcase} #{path} failed with #{response.status}"
      message += ": #{detail}" unless detail.empty?
      raise Error.new(message, status: response.status)
    end
  end
end
