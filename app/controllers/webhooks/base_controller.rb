module Webhooks
  # Base for inbound webhook endpoints. These are machine-to-machine: no CSRF
  # token, no session, and no browser-version gating (unlike ApplicationController,
  # which this intentionally does not inherit from).
  class BaseController < ActionController::Base
    skip_forgery_protection
  end
end
