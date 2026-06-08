require "test_helper"

module Github
  class WebhookSignatureTest < ActiveSupport::TestCase
    SECRET = "s3cr3t".freeze

    test "accepts a correct signature" do
      body = '{"a":1}'
      assert Github::WebhookSignature.valid?(payload: body, signature: sign(body), secret: SECRET)
    end

    test "rejects a tampered payload" do
      assert_not Github::WebhookSignature.valid?(payload: '{"a":2}', signature: sign('{"a":1}'), secret: SECRET)
    end

    test "rejects a wrong secret" do
      body = '{"a":1}'
      assert_not Github::WebhookSignature.valid?(payload: body, signature: sign(body, "other"), secret: SECRET)
    end

    test "rejects a blank signature" do
      assert_not Github::WebhookSignature.valid?(payload: "x", signature: "", secret: SECRET)
      assert_not Github::WebhookSignature.valid?(payload: "x", signature: nil, secret: SECRET)
    end

    test "rejects a blank secret" do
      body = "x"
      assert_not Github::WebhookSignature.valid?(payload: body, signature: sign(body), secret: "")
      assert_not Github::WebhookSignature.valid?(payload: body, signature: sign(body), secret: nil)
    end

    private

    def sign(body, secret = SECRET)
      "sha256=" + OpenSSL::HMAC.hexdigest("SHA256", secret, body)
    end
  end
end
