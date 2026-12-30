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

ActiveRecord::Schema[8.1].define(version: 2026_12_31_000005) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"

  create_table "active_storage_attachments", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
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

  create_table "active_storage_variant_records", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "article_versions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "article_id", null: false
    t.uuid "updater_id"
    t.integer "version", null: false
    t.string "title", null: false
    t.text "excerpt"
    t.text "body"
    t.string "filter", null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.index ["article_id", "version"], name: "index_article_versions_on_article_id_and_version", unique: true
    t.index ["updater_id"], name: "index_article_versions_on_updater_id"
  end

  create_table "articles", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "site_id", null: false
    t.uuid "user_id", null: false
    t.uuid "updater_id"
    t.string "title", null: false
    t.string "permalink", null: false
    t.text "excerpt"
    t.text "body"
    t.text "excerpt_html"
    t.text "body_html"
    t.string "filter", default: "textile", null: false
    t.datetime "published_at"
    t.integer "comment_age", default: 30, null: false
    t.integer "comments_count", default: 0, null: false
    t.integer "version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.virtual "search_vector", type: :tsvector, as: "((setweight(to_tsvector('simple'::regconfig, (COALESCE(title, ''::character varying))::text), 'A'::\"char\") || setweight(to_tsvector('simple'::regconfig, COALESCE(excerpt, ''::text)), 'B'::\"char\")) || setweight(to_tsvector('simple'::regconfig, COALESCE(body, ''::text)), 'C'::\"char\"))", stored: true
    t.string "meta_description"
    t.datetime "deleted_at"
    t.index ["deleted_at"], name: "index_articles_on_deleted_at", where: "(deleted_at IS NOT NULL)"
    t.index ["search_vector"], name: "index_articles_on_search_vector", using: :gin
    t.index ["site_id", "permalink"], name: "index_articles_on_site_id_and_permalink", unique: true, where: "(deleted_at IS NULL)"
    t.index ["site_id", "published_at"], name: "index_articles_on_site_id_and_published_at"
    t.index ["title"], name: "index_articles_on_title_trigrams", opclass: :gin_trgm_ops, using: :gin
    t.index ["updater_id"], name: "index_articles_on_updater_id"
    t.index ["user_id"], name: "index_articles_on_user_id"
  end

  create_table "assets", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "site_id", null: false
    t.uuid "user_id"
    t.string "title"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["site_id", "created_at"], name: "index_assets_on_site_id_and_created_at"
    t.index ["user_id"], name: "index_assets_on_user_id"
  end

  create_table "assigned_assets", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "article_id", null: false
    t.uuid "asset_id", null: false
    t.string "label"
    t.integer "position", default: 0, null: false
    t.index ["article_id", "asset_id"], name: "index_assigned_assets_on_article_id_and_asset_id", unique: true
    t.index ["asset_id"], name: "index_assigned_assets_on_asset_id"
  end

  create_table "assigned_sections", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "article_id", null: false
    t.uuid "section_id", null: false
    t.integer "position", default: 0, null: false
    t.index ["article_id", "section_id"], name: "index_assigned_sections_on_article_id_and_section_id", unique: true
    t.index ["section_id", "position"], name: "index_assigned_sections_on_section_id_and_position"
  end

  create_table "autosaves", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "site_id", null: false
    t.uuid "user_id", null: false
    t.uuid "article_id"
    t.jsonb "fields", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id"], name: "index_autosaves_on_article_id"
    t.index ["site_id"], name: "index_autosaves_on_site_id"
    t.index ["user_id", "site_id", "article_id"], name: "index_autosaves_on_user_id_and_site_id_and_article_id"
  end

  create_table "comments", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "site_id", null: false
    t.uuid "article_id", null: false
    t.uuid "user_id"
    t.string "author", limit: 100, null: false
    t.string "author_email"
    t.string "author_url"
    t.inet "author_ip", null: false
    t.string "user_agent"
    t.string "referrer"
    t.text "body", null: false
    t.text "body_html"
    t.string "filter", default: "textile", null: false
    t.boolean "approved", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "approved", "created_at"], name: "index_comments_on_article_id_and_approved_and_created_at"
    t.index ["site_id", "approved", "created_at"], name: "index_comments_on_site_id_and_approved_and_created_at"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "events", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "site_id", null: false
    t.uuid "article_id", null: false
    t.uuid "comment_id"
    t.uuid "user_id"
    t.string "mode", null: false
    t.string "title", null: false
    t.text "body"
    t.string "author", limit: 100
    t.datetime "created_at", null: false
    t.index ["article_id"], name: "index_events_on_article_id"
    t.index ["comment_id"], name: "index_events_on_comment_id"
    t.index ["site_id", "created_at"], name: "index_events_on_site_id_and_created_at"
    t.index ["user_id"], name: "index_events_on_user_id"
    t.check_constraint "mode::text = ANY (ARRAY['publish'::character varying::text, 'edit'::character varying::text, 'comment'::character varying::text])", name: "events_mode_check"
  end

  create_table "memberships", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "site_id", null: false
    t.uuid "user_id", null: false
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["site_id", "user_id"], name: "index_memberships_on_site_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_memberships_on_user_id"
  end

  create_table "redirects", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "site_id", null: false
    t.string "source", null: false
    t.string "target"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "automatic", default: false, null: false
    t.index ["site_id", "source"], name: "index_redirects_on_site_id_and_source", unique: true
  end

  create_table "sections", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "site_id", null: false
    t.string "name", null: false
    t.string "path", default: "", null: false
    t.boolean "paged", default: false, null: false
    t.integer "articles_per_page", default: 15, null: false
    t.string "archive_path", default: "archives", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "site_id, lower((path)::text)", name: "index_sections_on_site_and_lower_path", unique: true
  end

  create_table "sessions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "sites", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "title", null: false
    t.string "subtitle"
    t.string "email"
    t.string "host", null: false
    t.string "lang", default: "en", null: false
    t.string "timezone", default: "UTC", null: false
    t.string "filter", default: "textile", null: false
    t.integer "articles_per_page", default: 15, null: false
    t.boolean "approve_comments", default: false, null: false
    t.integer "comment_age", default: 30, null: false
    t.string "permalink_style", default: ":year/:month/:day/:permalink", null: false
    t.string "search_path", default: "search", null: false
    t.string "tag_path", default: "tags", null: false
    t.string "akismet_key"
    t.string "akismet_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["host"], name: "index_sites_on_host", unique: true
  end

  create_table "solid_queue_batch_executions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "job_id", null: false
    t.datetime "created_at", null: false
    t.uuid "batch_id", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "job_id", null: false
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "job_id", null: false
    t.datetime "created_at", null: false
    t.uuid "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "job_id", null: false
    t.datetime "created_at", null: false
    t.text "error"
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.uuid "batch_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "kind", null: false
    t.string "name", null: false
    t.datetime "last_heartbeat_at", null: false
    t.uuid "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "job_id", null: false
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "job_id", null: false
    t.datetime "created_at", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "job_id", null: false
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "taggings", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "tag_id", null: false
    t.string "taggable_type", null: false
    t.uuid "taggable_id", null: false
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
    t.index ["taggable_type", "taggable_id", "tag_id"], name: "index_taggings_on_taggable_and_tag", unique: true
  end

  create_table "tags", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "users", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.string "login", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "filter", default: "textile", null: false
    t.boolean "admin", default: false, null: false
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((email)::text)", name: "index_users_on_lower_email", unique: true
    t.index "lower((login)::text)", name: "index_users_on_lower_login", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "article_versions", "articles", on_delete: :cascade
  add_foreign_key "article_versions", "users", column: "updater_id"
  add_foreign_key "articles", "sites", on_delete: :cascade
  add_foreign_key "articles", "users"
  add_foreign_key "articles", "users", column: "updater_id"
  add_foreign_key "assets", "sites", on_delete: :cascade
  add_foreign_key "assets", "users", on_delete: :nullify
  add_foreign_key "assigned_assets", "articles", on_delete: :cascade
  add_foreign_key "assigned_assets", "assets", on_delete: :cascade
  add_foreign_key "assigned_sections", "articles", on_delete: :cascade
  add_foreign_key "assigned_sections", "sections", on_delete: :cascade
  add_foreign_key "autosaves", "articles", on_delete: :cascade
  add_foreign_key "autosaves", "sites", on_delete: :cascade
  add_foreign_key "autosaves", "users", on_delete: :cascade
  add_foreign_key "comments", "articles", on_delete: :cascade
  add_foreign_key "comments", "sites", on_delete: :cascade
  add_foreign_key "comments", "users", on_delete: :nullify
  add_foreign_key "events", "articles", on_delete: :cascade
  add_foreign_key "events", "comments", on_delete: :cascade
  add_foreign_key "events", "sites", on_delete: :cascade
  add_foreign_key "events", "users", on_delete: :nullify
  add_foreign_key "memberships", "sites", on_delete: :cascade
  add_foreign_key "memberships", "users", on_delete: :cascade
  add_foreign_key "redirects", "sites", on_delete: :cascade
  add_foreign_key "sections", "sites", on_delete: :cascade
  add_foreign_key "sessions", "users", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "taggings", "tags", on_delete: :cascade
end
