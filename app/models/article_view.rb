# How often an article was opened on one day, in its site's time zone. The client
# counts and sends batches; see Api::V1::ViewsController.
class ArticleView < ApplicationRecord
  BATCH_LIMIT = 10_000
  COUNT_LIMIT = 1_000_000

  belongs_to :article

  scope :since, ->(date) { where(viewed_on: date..) }

  # counts: { article id => views }. Unknown and deleted articles are ignored.
  # Rows are written in id order, so two batches at once can't block each other.
  def self.add(counts)
    counts = counts.select { |id, count| id.to_s.match?(/\A#{Permalink::UUID}\z/) && count.is_a?(Integer) && count.between?(1, COUNT_LIMIT) }
    return 0 if counts.empty?

    connection.exec_update(sanitize_sql([ <<~SQL, counts.to_json ]))
      INSERT INTO article_views AS totals (article_id, viewed_on, views)
      SELECT articles.id, (now() AT TIME ZONE sites.timezone)::date, sum(batch.value::integer)
      FROM jsonb_each_text(?::jsonb) AS batch
      JOIN articles ON articles.id = batch.key::uuid AND articles.deleted_at IS NULL
      JOIN sites ON sites.id = articles.site_id
      GROUP BY articles.id, sites.timezone
      ORDER BY articles.id
      ON CONFLICT (article_id, viewed_on) DO UPDATE SET views = totals.views + excluded.views
    SQL
  end

  def self.totals = group(:article_id).sum(:views)
end
