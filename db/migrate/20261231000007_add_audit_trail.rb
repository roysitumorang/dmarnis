# Records who made, changed and deleted each row, and logs every change.
#
# Triggers do both, so bulk updates, cascades, rake tasks and hand-written SQL
# are covered as well. The app names the person acting; see app/services/audit.rb.
class AddAuditTrail < ActiveRecord::Migration[8.1]
  # Can be deleted and brought back, so they have all six columns.
  CONTENT = %i[sites users sections articles comments assets redirects].freeze
  # Only ever added and removed. The log keeps who removed them.
  LINKS = %i[memberships tags taggings assigned_sections assigned_assets].freeze

  # Worked out from other columns: neither logged nor counted as a change.
  DERIVED = { articles: %w[body_html excerpt_html search_vector comments_count], comments: %w[body_html] }.freeze
  # The log says that these changed, not what they are.
  SECRET = { users: %w[password_digest], sites: %w[akismet_key] }.freeze

  def up
    add_columns
    make_indexes_ignore_deleted_rows
    create_log
    create_functions
    (CONTENT + LINKS).each { |table| add_triggers(table) }
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private

  def add_columns
    (CONTENT + LINKS).each do |table|
      change_table table do |t|
        t.datetime :created_at, null: false, default: -> { "now()" } unless column_exists?(table, :created_at)
        t.datetime :updated_at, null: false, default: -> { "now()" } unless column_exists?(table, :updated_at)
        t.datetime :deleted_at if CONTENT.include?(table) && !column_exists?(table, :deleted_at)
        people = CONTENT.include?(table) ? %i[created_by updated_by deleted_by] : %i[created_by updated_by]
        people.each { |column| t.uuid column }
      end
      people = %i[created_by updated_by] + (CONTENT.include?(table) ? %i[deleted_by] : [])
      people.each { |column| add_foreign_key table, :users, column:, on_delete: :nullify }
    end

    # What is already known about existing rows.
    execute "UPDATE articles SET created_by = user_id, updated_by = coalesce(updater_id, user_id)"
    execute "UPDATE assets SET created_by = user_id, updated_by = user_id"
    execute "UPDATE comments SET created_by = user_id, updated_by = user_id"
  end

  # Something deleted mustn't keep its address from being used again.
  def make_indexes_ignore_deleted_rows
    remove_index :sites, :host
    add_index :sites, :host, unique: true, where: "deleted_at IS NULL"
    remove_index :redirects, %i[site_id source]
    add_index :redirects, %i[site_id source], unique: true, where: "deleted_at IS NULL"
    remove_index :sections, name: "index_sections_on_site_and_lower_path"
    add_index :sections, "site_id, lower(path)", unique: true, where: "deleted_at IS NULL", name: "index_sections_on_site_and_lower_path"
    (CONTENT - %i[articles users]).each { |table| add_index table, :deleted_at, where: "deleted_at IS NOT NULL" }
  end

  def create_log
    # No foreign keys: the log outlives what it describes.
    create_table :audit_logs, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.string :table_name, null: false
      t.uuid :row_id, null: false
      t.string :action, null: false
      t.uuid :site_id
      t.uuid :user_id
      t.jsonb :old_values
      t.jsonb :new_values
      t.datetime :created_at, null: false, default: -> { "clock_timestamp()" }
      t.index %i[table_name row_id created_at]
      t.index %i[site_id created_at]
      t.index :created_at
      t.check_constraint "action IN ('create', 'update', 'trash', 'restore', 'delete')", name: "audit_logs_action_check"
    end
  end

  def create_functions
    execute <<~SQL
      CREATE FUNCTION dmarnis_actor() RETURNS uuid LANGUAGE sql STABLE AS $$
        SELECT nullif(current_setting('dmarnis.user_id', true), '')::uuid
      $$;

      -- Arguments: derived columns, separated by commas.
      CREATE FUNCTION dmarnis_stamp() RETURNS trigger LANGUAGE plpgsql AS $$
      DECLARE
        ignored text[] := string_to_array(TG_ARGV[0], ',') || '{created_at,created_by,updated_at,updated_by,deleted_by}'::text[];
      BEGIN
        IF TG_OP = 'INSERT' THEN
          NEW.created_by := coalesce(NEW.created_by, dmarnis_actor());
          NEW.updated_by := coalesce(NEW.updated_by, NEW.created_by);
          RETURN NEW;
        END IF;

        -- A mere touch says that something around the row changed, not the row.
        IF to_jsonb(NEW) - ignored = to_jsonb(OLD) - ignored THEN
          RETURN NEW;
        END IF;

        NEW.updated_by := dmarnis_actor();
        IF NEW.updated_at = OLD.updated_at THEN
          NEW.updated_at := clock_timestamp();
        END IF;
        IF to_jsonb(NEW) ? 'deleted_at' THEN
          IF NEW.deleted_at IS NULL THEN
            NEW.deleted_by := NULL;
          ELSIF OLD.deleted_at IS NULL THEN
            NEW.deleted_by := dmarnis_actor();
          END IF;
        END IF;
        RETURN NEW;
      END
      $$;

      -- Arguments: derived columns, then secret ones, each separated by commas.
      CREATE FUNCTION dmarnis_audit() RETURNS trigger LANGUAGE plpgsql AS $$
      DECLARE
        ignored text[] := string_to_array(TG_ARGV[0], ',') || '{created_by,updated_at,updated_by,deleted_by}'::text[];
        secret text;
        before jsonb;
        after jsonb;
        whole jsonb;
        action text := CASE TG_OP WHEN 'INSERT' THEN 'create' WHEN 'DELETE' THEN 'delete' ELSE 'update' END;
      BEGIN
        IF TG_OP <> 'INSERT' THEN before := to_jsonb(OLD); END IF;
        IF TG_OP <> 'DELETE' THEN after := to_jsonb(NEW); END IF;
        whole := coalesce(after, before);
        before := before - ignored;
        after := after - ignored;

        IF TG_OP = 'UPDATE' THEN
          SELECT jsonb_object_agg(key, before -> key), jsonb_object_agg(key, value) INTO before, after
          FROM jsonb_each(after) WHERE before -> key IS DISTINCT FROM value;
          IF after IS NULL THEN
            RETURN NULL;
          END IF;
          IF after ? 'deleted_at' THEN
            action := CASE WHEN after -> 'deleted_at' = 'null' THEN 'restore' ELSE 'trash' END;
          END IF;
        END IF;

        FOREACH secret IN ARRAY string_to_array(TG_ARGV[1], ',') LOOP
          IF before ? secret THEN before := before || jsonb_build_object(secret, '[hidden]'); END IF;
          IF after ? secret THEN after := after || jsonb_build_object(secret, '[hidden]'); END IF;
        END LOOP;

        INSERT INTO audit_logs (table_name, row_id, action, site_id, user_id, old_values, new_values)
        VALUES (TG_TABLE_NAME, (whole ->> 'id')::uuid, action,
                CASE TG_TABLE_NAME WHEN 'sites' THEN (whole ->> 'id')::uuid ELSE (whole ->> 'site_id')::uuid END,
                dmarnis_actor(), before, after);
        RETURN NULL;
      END
      $$;
    SQL
  end

  def add_triggers(table)
    derived = DERIVED.fetch(table, []).join(",")
    secret = SECRET.fetch(table, []).join(",")
    execute <<~SQL
      CREATE TRIGGER stamp BEFORE INSERT OR UPDATE ON #{table} FOR EACH ROW EXECUTE FUNCTION dmarnis_stamp('#{derived}');
      CREATE TRIGGER audit AFTER INSERT OR UPDATE OR DELETE ON #{table} FOR EACH ROW EXECUTE FUNCTION dmarnis_audit('#{derived}', '#{secret}');
    SQL
  end
end
