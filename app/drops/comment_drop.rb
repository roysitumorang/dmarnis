class CommentDrop < BaseDrop
  exposes_times :created_at

  def body = record.body_html || TextFilter.render_untrusted(record.body, record.filter)
  def title = record.article.title
  def author = escape(record.author)
  def author_email = escape(record.author_email)
  def author_url = record.author_url.presence && escape(record.author_url)
  def is_approved = record.approved?
  def new_record = record.new_record?
  def url = "#{site.article_path(record.article)}#comment-#{record.id}"

  def author_link
    author_url ? %(<a href="#{author_url}" rel="nofollow ugc">#{author}</a>) : "<span>#{author}</span>"
  end

  def presentation_class
    return "by-guest" if record.user_id.nil?

    record.user_id == record.article.user_id ? "by-author" : "by-user"
  end
end
