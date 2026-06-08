require "test_helper"

module Github
  class WebhookTest < ActiveSupport::TestCase
    test "normalizes a pull_request event" do
      attrs = Github::Webhook.new(
        event_name: "pull_request",
        delivery_id: "abc",
        payload: {
          "action" => "opened",
          "sender" => { "login" => "octocat" },
          "pull_request" => { "number" => 12, "html_url" => "https://example.com/pr/12" }
        }
      ).normalized_attributes

      assert_equal "github", attrs[:source]
      assert_equal "pull_request.opened", attrs[:event_type]
      assert_equal "octocat", attrs[:actor]
      assert_equal "pull_request", attrs[:subject_type]
      assert_equal "12", attrs[:subject_id]
      assert_equal "https://example.com/pr/12", attrs[:subject_url]
      assert_equal "abc", attrs[:delivery_id]
    end

    test "treats an issue_comment on a PR as a pull_request subject" do
      attrs = Github::Webhook.new(
        event_name: "issue_comment",
        delivery_id: "c1",
        payload: {
          "action" => "created",
          "issue" => {
            "number" => 5,
            "html_url" => "https://example.com/issues/5",
            "pull_request" => { "url" => "https://example.com/pr/5" }
          }
        }
      ).normalized_attributes

      assert_equal "issue_comment.created", attrs[:event_type]
      assert_equal "pull_request", attrs[:subject_type]
      assert_equal "5", attrs[:subject_id]
    end

    test "treats a plain issue_comment as an issue subject" do
      attrs = Github::Webhook.new(
        event_name: "issue_comment",
        delivery_id: "c2",
        payload: { "action" => "created", "issue" => { "number" => 9 } }
      ).normalized_attributes

      assert_equal "issue", attrs[:subject_type]
    end

    test "uses the id for check_run subjects" do
      attrs = Github::Webhook.new(
        event_name: "check_run",
        delivery_id: "ck",
        payload: {
          "action" => "completed",
          "check_run" => { "id" => 99, "html_url" => "https://example.com/cr/99" }
        }
      ).normalized_attributes

      assert_equal "check_run.completed", attrs[:event_type]
      assert_equal "check", attrs[:subject_type]
      assert_equal "99", attrs[:subject_id]
    end

    test "falls back to the raw event name when there is no action" do
      attrs = Github::Webhook.new(event_name: "push", delivery_id: "p", payload: {}).normalized_attributes

      assert_equal "push", attrs[:event_type]
      assert_nil attrs[:subject_type]
      assert_nil attrs[:subject_id]
    end
  end
end
