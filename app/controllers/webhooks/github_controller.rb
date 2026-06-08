module Webhooks
  # Receives GitHub webhook deliveries, verifies their signature, and stores
  # them as normalized Events. Triage and workflow dispatch happen later and
  # out of band — this endpoint only ingests.
  class GithubController < BaseController
    def create
      return head :unauthorized unless signature_valid?

      # GitHub sends a "ping" when a webhook is first configured. Acknowledge it
      # without persisting an event.
      return head :ok if github_event == "ping"

      # GitHub retries deliveries; ingestion is idempotent on the delivery id.
      # The pre-check handles the common retry; the unique index + rescue below
      # is the backstop for a concurrent duplicate.
      return head :ok if delivery_id.present? && Event.exists?(delivery_id: delivery_id)

      webhook = Github::Webhook.new(
        event_name: github_event,
        delivery_id: delivery_id,
        payload: parsed_payload
      )

      Event.create!(webhook.normalized_attributes)
      head :accepted
    rescue ActiveRecord::RecordNotUnique
      head :ok
    end

    private

    def signature_valid?
      Github::WebhookSignature.valid?(
        payload: request.raw_post,
        signature: request.headers["X-Hub-Signature-256"],
        secret: webhook_secret
      )
    end

    def parsed_payload
      JSON.parse(request.raw_post.presence || "{}")
    rescue JSON::ParserError
      {}
    end

    def github_event
      request.headers["X-GitHub-Event"]
    end

    def delivery_id
      request.headers["X-GitHub-Delivery"]
    end

    def webhook_secret
      Rails.application.credentials.dig(:github, :webhook_secret) ||
        ENV["GITHUB_WEBHOOK_SECRET"]
    end
  end
end
