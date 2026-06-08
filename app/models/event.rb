# A normalized record of something that happened outside Cudgel.
#
# Adapters (GitHub today, Linear/manual later) translate their native payloads
# into these source-agnostic attributes. The original payload is retained in
# +raw_payload+ for audit; downstream triage reads the normalized columns.
class Event < ApplicationRecord
  SOURCES = %w[github linear manual].freeze

  validates :source, presence: true, inclusion: { in: SOURCES }
  validates :event_type, presence: true
  validates :received_at, presence: true

  before_validation :set_received_at, on: :create

  private

  def set_received_at
    self.received_at ||= Time.current
  end
end
