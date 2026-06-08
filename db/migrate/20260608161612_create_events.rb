class CreateEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :events do |t|
      # Owner of the event. Nullable until auth/users land; will become an FK.
      t.bigint :user_id

      # Source-agnostic normalization.
      t.string :source, null: false
      t.string :event_type, null: false
      t.string :actor
      t.string :subject_type
      t.string :subject_id
      t.string :subject_url

      # Repository the event belongs to. Resolved during triage; FK added with
      # the repositories table.
      t.bigint :repository_id
      t.string :project_key

      # Provider-supplied delivery identifier, used for idempotent ingestion.
      t.string :delivery_id

      t.jsonb :raw_payload, null: false, default: {}
      t.datetime :received_at, null: false

      t.timestamps
    end

    add_index :events, :delivery_id, unique: true, where: "delivery_id IS NOT NULL"
    add_index :events, [ :source, :event_type ]
    add_index :events, :repository_id
    add_index :events, :received_at
  end
end
