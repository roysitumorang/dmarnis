# Switches every table from bigint to UUID v7 keys and remaps existing rows.
#
# The new ids embed each row's created_at, so "order by id" still means "oldest
# first". Needs PostgreSQL 18 or newer, which has uuidv7() built in.
class ConvertPrimaryKeysToUuidV7 < ActiveRecord::Migration[8.1]
  TABLES = %w[
    sites users sessions memberships sections articles article_versions assigned_sections comments assets
    assigned_assets tags taggings events redirects
    active_storage_blobs active_storage_attachments active_storage_variant_records
  ].freeze

  # Polymorphic references: table => [ type column, id column, { type => table } ]
  POLYMORPHIC = {
    "taggings" => [ "taggable_type", "taggable_id", { "Article" => "articles", "Asset" => "assets" } ],
    "active_storage_attachments" => [ "record_type", "record_id", {
      "Asset" => "assets", "ActiveStorage::VariantRecord" => "active_storage_variant_records"
    } ]
  }.freeze

  def up
    raise "PostgreSQL 18 or newer is required for uuidv7()" if connection.database_version < 180_000

    build_id_map
    foreign_keys = TABLES.flat_map { |table| connection.foreign_keys(table) }
    foreign_keys.each { |key| remove_foreign_key key.from_table, name: key.name }

    convert_polymorphic_references
    foreign_keys.each { |key| convert_column key.from_table, key.column, "'#{key.to_table}'" }
    TABLES.each { |table| convert_primary_key table }

    foreign_keys.each { |key| add_foreign_key key.from_table, key.to_table, column: key.column, on_delete: key.on_delete }
    site_ids = select_rows("SELECT old_id, new_id FROM id_map WHERE table_name = 'sites'")
    execute "DROP FUNCTION pg_temp.new_id(text, bigint)"
    execute "DROP TABLE id_map"
    rename_theme_directories(site_ids)
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private

  def build_id_map
    execute <<~SQL
      CREATE TEMP TABLE id_map (table_name text, old_id bigint, new_id uuid NOT NULL, PRIMARY KEY (table_name, old_id))
    SQL
    TABLES.each do |table|
      shift = column_exists?(table, :created_at) ? "uuidv7(created_at - (now() AT TIME ZONE 'UTC'))" : "uuidv7()"
      order = column_exists?(table, :created_at) ? "created_at, id" : "id"
      execute "INSERT INTO id_map SELECT '#{table}', id, #{shift} FROM (SELECT * FROM #{table} ORDER BY #{order}) AS rows"
    end
    execute "ANALYZE id_map"
    execute <<~SQL
      CREATE FUNCTION pg_temp.new_id(text, bigint) RETURNS uuid LANGUAGE sql STABLE
      AS 'SELECT new_id FROM id_map WHERE table_name = $1 AND old_id = $2'
    SQL
  end

  def convert_polymorphic_references
    POLYMORPHIC.each do |table, (type, id, targets)|
      target = "CASE #{type} #{targets.map { |name, to| "WHEN '#{name}' THEN '#{to}'" }.join(' ')} END"
      # Nothing enforces these references, so leftovers may point at deleted rows.
      execute "DELETE FROM #{table} WHERE pg_temp.new_id(#{target}, #{id}) IS NULL"
      convert_column table, id, target
    end
  end

  # ALTER ... TYPE rebuilds the column's indexes, so none have to be recreated by hand.
  def convert_column(table, column, target)
    execute "ALTER TABLE #{table} ALTER COLUMN #{column} TYPE uuid USING pg_temp.new_id(#{target}, #{column})"
  end

  def convert_primary_key(table)
    sequence = select_value("SELECT pg_get_serial_sequence('#{table}', 'id')")
    execute "ALTER TABLE #{table} ALTER COLUMN id DROP DEFAULT"
    execute "DROP SEQUENCE #{sequence}" if sequence
    convert_column table, "id", "'#{table}'"
    execute "ALTER TABLE #{table} ALTER COLUMN id SET DEFAULT uuidv7()"
  end

  # Themes live in storage/themes/site-ID.
  def rename_theme_directories(site_ids)
    root = Pathname(Rails.configuration.x.themes_root)
    site_ids.each do |old_id, new_id|
      directory = root.join("site-#{old_id}")
      directory.rename(root.join("site-#{new_id}")) if directory.directory?
    end
  end
end
