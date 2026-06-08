module Github
  # Translates a GitHub webhook delivery (the +X-GitHub-Event+ name, the
  # +X-GitHub-Delivery+ id, and the parsed JSON body) into the source-agnostic
  # attributes an Event is stored with.
  #
  # This is the adapter edge: GitHub-specific knowledge lives here so the core
  # stays source-agnostic. Repository resolution (repository_id) is deliberately
  # left to triage; this object only normalizes what the payload already carries.
  class Webhook
    SOURCE = "github".freeze

    def initialize(event_name:, delivery_id:, payload:)
      @event_name = event_name.to_s
      @delivery_id = delivery_id
      @payload = payload || {}
    end

    def normalized_attributes
      {
        source: SOURCE,
        event_type: event_type,
        actor: actor,
        subject_type: subject_type,
        subject_id: subject_id,
        subject_url: subject_url,
        delivery_id: @delivery_id,
        raw_payload: @payload
      }
    end

    private

    def action
      @payload["action"]
    end

    # A stable, GitHub-namespaced type such as "pull_request.opened" or
    # "issue_comment.created". Cross-source unification is later work.
    def event_type
      [ @event_name, action ].compact_blank.join(".")
    end

    def actor
      @payload.dig("sender", "login")
    end

    def subject
      case @event_name
      when "pull_request", "pull_request_review", "pull_request_review_comment"
        @payload["pull_request"]
      when "issues", "issue_comment"
        @payload["issue"]
      when "check_run"
        @payload["check_run"]
      when "check_suite"
        @payload["check_suite"]
      when "workflow_run"
        @payload["workflow_run"]
      end
    end

    def subject_type
      case @event_name
      when "pull_request", "pull_request_review", "pull_request_review_comment"
        "pull_request"
      when "issues"
        "issue"
      when "issue_comment"
        # issue_comment fires for PRs too; GitHub marks those with a
        # "pull_request" key on the issue.
        @payload.dig("issue", "pull_request") ? "pull_request" : "issue"
      when "check_run", "check_suite"
        "check"
      when "workflow_run"
        "workflow_run"
      end
    end

    def subject_id
      return unless subject

      (subject["number"] || subject["id"])&.to_s
    end

    def subject_url
      subject&.dig("html_url")
    end
  end
end
