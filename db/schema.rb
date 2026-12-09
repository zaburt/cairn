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

ActiveRecord::Schema[8.1].define(version: 2026_12_09_000002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "unaccent"

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "dues_entries", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "created_by_id"
    t.string "kind", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.date "entered_on", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_dues_entries_on_created_by_id"
    t.index ["user_id"], name: "index_dues_entries_on_user_id"
  end

  create_table "dues_rates", force: :cascade do |t|
    t.integer "year", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["year"], name: "index_dues_rates_on_year", unique: true
  end

  create_table "event_leaders", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id", "user_id"], name: "index_event_leaders_on_event_id_and_user_id", unique: true
    t.index ["event_id"], name: "index_event_leaders_on_event_id"
    t.index ["user_id"], name: "index_event_leaders_on_user_id"
  end

  create_table "event_participations", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "user_id", null: false
    t.string "status", default: "registered", null: false
    t.datetime "registered_at", null: false
    t.datetime "cancelled_at"
    t.text "cancellation_note"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "event_stop_id"
    t.index ["event_id", "user_id"], name: "index_event_participations_on_event_id_and_user_id", unique: true
    t.index ["event_id"], name: "index_event_participations_on_event_id"
    t.index ["event_stop_id"], name: "index_event_participations_on_event_stop_id"
    t.index ["status"], name: "index_event_participations_on_status"
    t.index ["user_id"], name: "index_event_participations_on_user_id"
  end

  create_table "event_stops", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "stop_id", null: false
    t.index ["event_id", "stop_id"], name: "index_event_stops_on_event_id_and_stop_id", unique: true
    t.index ["event_id"], name: "index_event_stops_on_event_id"
    t.index ["stop_id"], name: "index_event_stops_on_stop_id"
  end

  create_table "event_types", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_event_types_on_lower_name", unique: true
  end

  create_table "events", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at"
    t.bigint "event_type_id", null: false
    t.string "status", default: "draft", null: false
    t.datetime "registration_deadline"
    t.boolean "self_registration", default: false, null: false
    t.bigint "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "distance", precision: 7, scale: 1
    t.index ["created_by_id"], name: "index_events_on_created_by_id"
    t.index ["event_type_id"], name: "index_events_on_event_type_id"
    t.index ["starts_at"], name: "index_events_on_starts_at"
  end

  create_table "events_labels", id: false, force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "label_id", null: false
    t.index ["event_id", "label_id"], name: "index_events_labels_on_event_id_and_label_id", unique: true
    t.index ["label_id"], name: "index_events_labels_on_label_id"
  end

  create_table "labels", force: :cascade do |t|
    t.string "name", null: false
    t.string "color", default: "#111111", null: false
    t.string "background_color", default: "#ffc400", null: false
    t.bigint "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_labels_on_lower_name", unique: true
    t.index ["user_id"], name: "index_labels_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "stops", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_stops_on_lower_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "login", null: false
    t.string "email"
    t.string "password_digest", null: false
    t.string "name", null: false
    t.string "phone"
    t.string "id_number"
    t.string "license_number"
    t.string "membership_number"
    t.string "role", default: "member", null: false
    t.boolean "active", default: true, null: false
    t.string "locale", default: "en", null: false
    t.string "date_format", default: "dmy", null: false
    t.string "time_format", default: "24h", null: false
    t.string "theme", default: "auto", null: false
    t.integer "page_size", default: 50, null: false
    t.boolean "must_change_password", default: false, null: false
    t.datetime "gravatar_fetched_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "membership_started_on"
    t.index "lower((email)::text)", name: "index_users_on_lower_email", unique: true, where: "(email IS NOT NULL)"
    t.index "lower((login)::text)", name: "index_users_on_lower_login", unique: true
    t.index ["id_number"], name: "index_users_on_id_number", unique: true, where: "(id_number IS NOT NULL)"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "dues_entries", "users"
  add_foreign_key "dues_entries", "users", column: "created_by_id"
  add_foreign_key "event_leaders", "events"
  add_foreign_key "event_leaders", "users"
  add_foreign_key "event_participations", "event_stops", on_delete: :nullify
  add_foreign_key "event_participations", "events"
  add_foreign_key "event_participations", "users"
  add_foreign_key "event_stops", "events"
  add_foreign_key "event_stops", "stops"
  add_foreign_key "events", "event_types"
  add_foreign_key "events", "users", column: "created_by_id"
  add_foreign_key "labels", "users"
  add_foreign_key "sessions", "users"
end
