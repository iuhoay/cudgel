# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_06_08_161612) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "events", force: :cascade do |t|
    t.string "actor"
    t.datetime "created_at", null: false
    t.string "delivery_id"
    t.string "event_type", null: false
    t.string "project_key"
    t.jsonb "raw_payload", default: {}, null: false
    t.datetime "received_at", null: false
    t.bigint "repository_id"
    t.string "source", null: false
    t.string "subject_id"
    t.string "subject_type"
    t.string "subject_url"
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["delivery_id"], name: "index_events_on_delivery_id", unique: true, where: "(delivery_id IS NOT NULL)"
    t.index ["received_at"], name: "index_events_on_received_at"
    t.index ["repository_id"], name: "index_events_on_repository_id"
    t.index ["source", "event_type"], name: "index_events_on_source_and_event_type"
  end
end
