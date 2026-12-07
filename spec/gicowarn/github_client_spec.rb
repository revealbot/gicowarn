# frozen_string_literal: true

RSpec.describe Gicowarn::GithubClient do
  let(:transport) { FakeTransport.new }
  let(:client) { described_class.new(token: "secret-token", api_url: "https://api.example.com", transport: transport) }

  describe "#get_all" do
    it "sends auth and API headers" do
      transport.respond(body: [])

      client.get_all("/repos/acme/app/pulls")

      headers = transport.requests.first.headers
      expect(headers["Authorization"]).to eq("Bearer secret-token")
      expect(headers["Accept"]).to eq("application/vnd.github+json")
      expect(headers["X-GitHub-Api-Version"]).to eq("2022-11-28")
      expect(headers["User-Agent"]).to eq("gicowarn")
    end

    it "adds query parameters to the URL" do
      transport.respond(body: [])

      client.get_all("/repos/acme/app/pulls", state: "open", per_page: 100)

      expect(transport.requests.first.url).to eq("https://api.example.com/repos/acme/app/pulls?state=open&per_page=100")
    end

    it "follows the next link and joins all pages" do
      next_url = "https://api.example.com/repositories/1/pulls?page=2"
      transport
        .respond(body: [{ "number" => 1 }],
                 headers: { "link" => "<#{next_url}>; rel=\"next\", <https://api.example.com/x?page=2>; rel=\"last\"" })
        .respond(body: [{ "number" => 2 }])

      result = client.get_all("/repos/acme/app/pulls")

      expect(result).to eq([{ "number" => 1 }, { "number" => 2 }])
      expect(transport.requests.map(&:url).last).to eq(next_url)
    end

    it "stops when the link header has no next page" do
      transport.respond(body: [{ "number" => 1 }],
                        headers: { "link" => "<https://api.example.com/x?page=1>; rel=\"prev\"" })

      expect(client.get_all("/x")).to eq([{ "number" => 1 }])
      expect(transport.requests.size).to eq(1)
    end
  end

  describe "writes" do
    it "posts a JSON body and returns the parsed response" do
      transport.respond(status: 201, body: { "id" => 5 })

      expect(client.post("/repos/acme/app/issues/1/comments", body: "hi")).to eq({ "id" => 5 })

      request = transport.requests.first
      expect(request.http_method).to eq(:post)
      expect(JSON.parse(request.body)).to eq({ "body" => "hi" })
      expect(request.headers["Content-Type"]).to eq("application/json")
    end

    it "patches a JSON body" do
      transport.respond(body: { "id" => 5 })

      client.patch("/repos/acme/app/issues/comments/5", body: "new")

      expect(transport.requests.first.http_method).to eq(:patch)
    end

    it "accepts an empty body from delete" do
      transport.respond(status: 204, body: "")

      expect(client.delete("/repos/acme/app/issues/comments/5")).to be_nil
      expect(transport.requests.first.http_method).to eq(:delete)
    end
  end

  describe "errors" do
    it "raises with the status and the API message" do
      transport.respond(status: 403, body: { "message" => "Resource not accessible by integration" })

      expect { client.get_all("/x") }.to raise_error(described_class::Error) { |error|
        expect(error.status).to eq(403)
        expect(error.message).to eq("GitHub API GET /x failed with 403: Resource not accessible by integration")
      }
    end

    it "raises when the error body is not JSON" do
      transport.respond(status: 502, body: "<html>Bad gateway</html>")

      expect { client.post("/x", {}) }.to raise_error(described_class::Error, %r{POST /x failed with 502})
    end

    it "does not show the token in error messages" do
      transport.respond(status: 401, body: { "message" => "Bad credentials" })

      expect { client.get_all("/x") }.to raise_error(described_class::Error) { |error|
        expect(error.message).not_to include("secret-token")
      }
    end
  end

  it "rejects an empty token" do
    expect { described_class.new(token: "", transport: transport) }.to raise_error(ArgumentError, /token/)
  end
end
