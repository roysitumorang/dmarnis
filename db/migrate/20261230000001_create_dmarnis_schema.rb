class CreateDmarnisSchema < ActiveRecord::Migration[8.1]
  def change
    create_table :sites do |t|
      t.string  :title, null: false
      t.string  :subtitle
      t.string  :email
      t.string  :host, null: false, index: { unique: true }
      t.string  :lang, null: false, default: "en"
      t.string  :timezone, null: false, default: "UTC"
      t.string  :filter, null: false, default: "textile"
      t.integer :articles_per_page, null: false, default: 15
      t.boolean :approve_comments, null: false, default: false
      t.integer :comment_age, null: false, default: 30
      t.string  :permalink_style, null: false, default: ":year/:month/:day/:permalink"
      t.string  :search_path, null: false, default: "search"
      t.string  :tag_path, null: false, default: "tags"
      t.string  :tag_layout
      t.string  :current_theme, null: false, default: "default"
      t.string  :akismet_key
      t.string  :akismet_url
      t.timestamps
    end

    create_table :users do |t|
      t.string   :login, null: false
      t.string   :email, null: false
      t.string   :password_digest, null: false
      t.string   :filter, null: false, default: "textile"
      t.boolean  :admin, null: false, default: false
      t.datetime :deleted_at
      t.timestamps
      t.index "lower(login)", unique: true, name: "index_users_on_lower_login"
      t.index "lower(email)", unique: true, name: "index_users_on_lower_email"
    end

    create_table :sessions do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :ip_address
      t.string :user_agent
      t.timestamps
    end

    create_table :memberships do |t|
      t.references :site, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.boolean :admin, null: false, default: false
      t.timestamps
      t.index %i[site_id user_id], unique: true
    end

    create_table :sections do |t|
      t.references :site, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string  :name, null: false
      t.string  :path, null: false, default: ""
      t.boolean :paged, null: false, default: false
      t.integer :articles_per_page, null: false, default: 15
      t.string  :layout
      t.string  :template
      t.string  :archive_path, null: false, default: "archives"
      t.string  :archive_template
      t.integer :position, null: false, default: 0
      t.timestamps
      t.index "site_id, lower(path)", unique: true, name: "index_sections_on_site_and_lower_path"
    end

    create_table :articles do |t|
      t.references :site, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: true
      t.references :updater, foreign_key: { to_table: :users }
      t.string   :title, null: false
      t.string   :permalink, null: false
      t.text     :excerpt
      t.text     :body
      t.text     :excerpt_html
      t.text     :body_html
      t.string   :filter, null: false, default: "textile"
      t.datetime :published_at
      t.integer  :comment_age, null: false, default: 30
      t.integer  :comments_count, null: false, default: 0
      t.integer  :version, null: false, default: 0
      t.timestamps
      # "simple" does no stemming, so search behaves the same in every language.
      t.virtual :search_vector, type: :tsvector, stored: true, as: <<~SQL.squish
        setweight(to_tsvector('simple', coalesce(title, '')), 'A') ||
        setweight(to_tsvector('simple', coalesce(excerpt, '')), 'B') ||
        setweight(to_tsvector('simple', coalesce(body, '')), 'C')
      SQL
      t.index %i[site_id permalink], unique: true
      t.index %i[site_id published_at]
      t.index :search_vector, using: :gin
    end

    create_table :article_versions do |t|
      t.references :article, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :updater, foreign_key: { to_table: :users }
      t.integer  :version, null: false
      t.string   :title, null: false
      t.text     :excerpt
      t.text     :body
      t.string   :filter, null: false
      t.datetime :published_at
      t.datetime :created_at, null: false
      t.index %i[article_id version], unique: true
    end

    create_table :assigned_sections do |t|
      t.references :article, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :section, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.integer :position, null: false, default: 0
      t.index %i[article_id section_id], unique: true
      t.index %i[section_id position]
    end

    create_table :comments do |t|
      t.references :site, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :article, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string  :author, null: false, limit: 100
      t.string  :author_email
      t.string  :author_url
      t.inet    :author_ip, null: false
      t.string  :user_agent
      t.string  :referrer
      t.text    :body, null: false
      t.text    :body_html
      t.string  :filter, null: false, default: "textile"
      t.boolean :approved, null: false, default: false
      t.timestamps
      t.index %i[article_id approved created_at]
      t.index %i[site_id approved created_at]
    end

    create_table :assets do |t|
      t.references :site, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string :title
      t.timestamps
      t.index %i[site_id created_at]
    end

    create_table :assigned_assets do |t|
      t.references :article, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :asset, null: false, foreign_key: { on_delete: :cascade }
      t.string  :label
      t.integer :position, null: false, default: 0
      t.index %i[article_id asset_id], unique: true
    end

    create_table :tags do |t|
      t.string :name, null: false, index: { unique: true }
    end

    create_table :taggings do |t|
      t.references :tag, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :taggable, polymorphic: true, null: false, index: false
      t.index %i[taggable_type taggable_id tag_id], unique: true, name: "index_taggings_on_taggable_and_tag"
      t.index :tag_id
    end

    create_table :events do |t|
      t.references :site, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :article, null: false, foreign_key: { on_delete: :cascade }
      t.references :comment, foreign_key: { on_delete: :cascade }
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string   :mode, null: false
      t.string   :title, null: false
      t.text     :body
      t.string   :author, limit: 100
      t.datetime :created_at, null: false
      t.index %i[site_id created_at]
      t.check_constraint "mode IN ('publish', 'edit', 'comment')", name: "events_mode_check"
    end

    create_table :redirects do |t|
      t.references :site, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :source, null: false
      t.string :target
      t.timestamps
      t.index %i[site_id source], unique: true
    end
  end
end
