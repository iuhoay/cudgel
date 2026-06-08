require "test_helper"

module Webhooks
  class GithubControllerTest < ActionDispatch::IntegrationTest
    WEBHOOK_SECRET = "test-webhook-secret".freeze

    setup do
      @original_secret = ENV["GITHUB_WEBHOOK_SECRET"]
      ENV["GITHUB_WEBHOOK_SECRET"] = WEBHOOK_SECRET
    end

    teardown do
      ENV["GITHUB_WEBHOOK_SECRET"] = @original_secret
    end

    test "stores a normalized event for a valid pull_request delivery" do
      body = {
        action: "opened",
        sender: { login: "octocat" },
        pull_request: { number: 12, html_url: "https://github.com/iuhoay/cudgel/pull/12" },
        repository: { full_name: "iuhoay/cudgel" }
      }.to_json

      assert_difference -> { Event.count }, 1 do
        post_webhook(body, event: "pull_request", delivery: "d-1")
      end

      assert_response :accepted
      event = Event.last
      assert_equal "github", event.source
      assert_equal "pull_request.opened", event.event_type
      assert_equal "octocat", event.actor
      assert_equal "pull_request", event.subject_type
      assert_equal "12", event.subject_id
      assert_equal "https://github.com/iuhoay/cudgel/pull/12", event.subject_url
      assert_equal "d-1", event.delivery_id
      assert_equal "iuhoay/cudgel", event.raw_payload.dig("repository", "full_name")
    end

    test "rejects an invalid signature" do
      body = { action: "opened" }.to_json

      assert_no_difference -> { Event.count } do
        post webhooks_github_path, params: body,
          headers: headers(event: "pull_request", delivery: "d-2", signature: "sha256=deadbeef")
      end

      assert_response :unauthorized
    end

    test "rejects a missing signature" do
      body = { action: "opened" }.to_json

      assert_no_difference -> { Event.count } do
        post webhooks_github_path, params: body,
          headers: headers(event: "pull_request", delivery: "d-3", signature: nil)
      end

      assert_response :unauthorized
    end

    test "acknowledges a ping without storing an event" do
      body = { zen: "Keep it logically awesome." }.to_json

      assert_no_difference -> { Event.count } do
        post_webhook(body, event: "ping", delivery: "d-4")
      end

      assert_response :ok
    end

    test "is idempotent across retried deliveries" do
      body = {
        action: "opened",
        sender: { login: "octocat" },
        pull_request: { number: 7, html_url: "https://example.com/pr/7" }
      }.to_json

      assert_difference -> { Event.count }, 1 do
        post_webhook(body, event: "pull_request", delivery: "dup")
        post_webhook(body, event: "pull_request", delivery: "dup")
      end

      assert_response :ok
    end

    private

    def post_webhook(body, event:, delivery:)
      post webhooks_github_path, params: body,
        headers: headers(event: event, delivery: delivery, signature: sign(body))
    end

    def headers(event:, delivery:, signature:)
      {
        "Content-Type" => "application/json",
        "X-GitHub-Event" => event,
        "X-GitHub-Delivery" => delivery,
        "X-Hub-Signature-256" => signature
      }.compact
    end

    def sign(body, secret = WEBHOOK_SECRET)
      "sha256=" + OpenSSL::HMAC.hexdigest("SHA256", secret, body)
    end
  end
end
