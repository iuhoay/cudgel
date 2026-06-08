require "test_helper"

class EventTest < ActiveSupport::TestCase
  test "a github event is valid" do
    event = Event.new(source: "github", event_type: "pull_request.opened")
    assert event.valid?
  end

  test "requires a known source" do
    event = Event.new(source: "bitbucket", event_type: "x")
    assert_not event.valid?
    assert event.errors[:source].present?
  end

  test "requires an event_type" do
    event = Event.new(source: "github")
    assert_not event.valid?
    assert event.errors[:event_type].present?
  end

  test "defaults received_at on create" do
    event = Event.create!(source: "manual", event_type: "note.created")
    assert_not_nil event.received_at
  end

  test "does not overwrite a provided received_at" do
    at = 2.days.ago
    event = Event.create!(source: "manual", event_type: "note.created", received_at: at)
    assert_in_delta at, event.received_at, 1.second
  end
end
