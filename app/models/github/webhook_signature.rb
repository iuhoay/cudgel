module Github
  # Verifies the HMAC-SHA256 signature GitHub sends in the
  # +X-Hub-Signature-256+ header against the configured shared secret.
  #
  # The comparison is constant-time and the digest is computed over the exact
  # raw request body, so callers must pass the unparsed payload bytes.
  module WebhookSignature
    PREFIX = "sha256=".freeze

    module_function

    def valid?(payload:, signature:, secret:)
      return false if secret.blank? || signature.blank?

      expected = PREFIX + OpenSSL::HMAC.hexdigest("SHA256", secret, payload)
      ActiveSupport::SecurityUtils.secure_compare(expected, signature)
    end
  end
end
