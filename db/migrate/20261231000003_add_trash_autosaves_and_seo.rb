class AddTrashAutosavesAndSeo < ActiveRecord::Migration[8.1]
  def change
    add_column :articles, :meta_description, :string
    add_column :articles, :deleted_at, :datetime
    add_index :articles, :deleted_at, where: "deleted_at IS NOT NULL"

    # An article in the trash mustn't keep its permalink from being reused.
    remove_index :articles, %i[site_id permalink], unique: true
    add_index :articles, %i[site_id permalink], unique: true, where: "deleted_at IS NULL"

    add_column :redirects, :automatic, :boolean, null: false, default: false

    create_table :autosaves, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :site, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :article, type: :uuid, foreign_key: { on_delete: :cascade }
      t.jsonb :fields, null: false, default: {}
      t.timestamps
      t.index %i[user_id site_id article_id]
    end
  end
end
