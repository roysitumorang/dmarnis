# One row per article and day. It isn't content, so it has no audit trail.
class CreateArticleViews < ActiveRecord::Migration[8.1]
  def change
    create_table :article_views, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :article, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.date :viewed_on, null: false
      t.integer :views, null: false, default: 0
      t.index %i[article_id viewed_on], unique: true
      t.check_constraint "views >= 0", name: "article_views_views_check"
    end
  end
end
