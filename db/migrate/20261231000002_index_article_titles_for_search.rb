# Search matches the full-text index OR part of the title. Without an index for
# the second half, PostgreSQL has to read every article and ignores the first.
class IndexArticleTitlesForSearch < ActiveRecord::Migration[8.1]
  def change
    enable_extension "pg_trgm"
    add_index :articles, :title, using: :gin, opclass: :gin_trgm_ops, name: "index_articles_on_title_trigrams"
  end
end
