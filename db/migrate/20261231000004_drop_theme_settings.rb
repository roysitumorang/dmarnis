# Pages are drawn by dmarnis-client now. Theme files in storage/themes are left
# on disk; delete them yourself once nothing in them is needed.
class DropThemeSettings < ActiveRecord::Migration[8.1]
  def change
    remove_column :sites, :current_theme, :string, null: false, default: "default"
    remove_column :sites, :tag_layout, :string
    remove_column :sections, :layout, :string
    remove_column :sections, :template, :string
    remove_column :sections, :archive_template, :string
  end
end
