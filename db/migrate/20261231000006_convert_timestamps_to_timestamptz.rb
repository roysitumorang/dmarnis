# Rails has always written UTC here, so only the type changes, not the moment.
class ConvertTimestampsToTimestamptz < ActiveRecord::Migration[8.1]
  def up
    columns = select_rows(<<~SQL)
      SELECT table_name, column_name FROM information_schema.columns
      JOIN information_schema.tables USING (table_schema, table_name)
      WHERE table_schema = current_schema() AND table_type = 'BASE TABLE' AND data_type = 'timestamp without time zone'
    SQL
    columns.group_by(&:first).each do |table, pairs|
      changes = pairs.map { |_, column| "ALTER COLUMN #{quote_column_name(column)} TYPE timestamptz(6) USING #{quote_column_name(column)} AT TIME ZONE 'UTC'" }
      execute "ALTER TABLE #{quote_table_name(table)} #{changes.join(', ')}"
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
