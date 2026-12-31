# The JSON the admin works with.
class AdminPresenter
  SITE_FIELDS = %i[title subtitle email lang timezone filter articles_per_page approve_comments comment_age
                   permalink_style search_path tag_path akismet_key akismet_url].freeze

  def initialize(site, user)
    @site = site
    @user = user
  end

  def page(paginator, &) = { items: paginator.map(&), page: paginator.page, pages: paginator.pages, total: paginator.total }
  def can_remove?(record) = @user.admin_of?(@site) || record.user_id == @user.id

  def article_row(article, views:)
    { id: article.id, title: article.title, status: article.status, author: article.user.login, sections: article.sections.map(&:name),
      comments_count: article.comments_count, views:, published_at: article.published_at }
  end

  def article(article)
    article.slice(:id, :title, :permalink, :excerpt, :body, :meta_description, :filter, :comment_age, :tag_list, :version).merge(
      status: article.status, published_at: article.published_at&.strftime("%Y-%m-%dT%H:%M"), section_ids: article.section_ids,
      url: (@site.article_path(article) if article.published?), can_remove: can_remove?(article),
      assets: article.assigned_assets.joins(:asset).merge(Asset.kept).includes(asset: { file_attachment: :blob }).map { |assigned| asset_row(assigned.asset).merge(label: assigned.label) },
      versions: article.versions.includes(:updater).map { |version| { version: version.version, updater: version.updater&.login, created_at: version.created_at } }
    )
  end

  # deleted_by is an id here; the controller looks all the names up at once.
  def trashed(item)
    title, detail =
      case item
      when Article then [ item.title, item.user.login ]
      when Comment then [ item.author, "#{Nokogiri::HTML5.fragment(item.body_html.to_s).text.squish.truncate(140)} (on #{item.article.title})" ]
      when Asset then [ item.title, item.filename ]
      when Section then [ item.name, "/#{item.path}" ]
      when Redirect then [ "/#{item.source}", item.target || "Not found" ]
      when Site then [ item.title, item.host ]
      end
    { id: item.id, title:, detail:, deleted_at: item.deleted_at, deleted_by: item.deleted_by,
      can_remove: !item.respond_to?(:user_id) || item.is_a?(Comment) || can_remove?(item) }
  end

  def autosave(autosave)
    { id: autosave.id, title: autosave.title, updated_at: autosave.updated_at, fields: autosave.fields }
  end

  def comment(comment)
    comment.slice(:id, :author, :author_email, :author_url, :body, :body_html, :approved, :created_at, :article_id)
           .merge(author_ip: comment.author_ip.to_s, article_title: comment.article.title)
  end

  def section(section, articles_count: nil)
    section.slice(:id, :name, :path, :paged, :articles_per_page, :archive_path).merge({ home: section.home?, articles_count: }.compact)
  end

  def asset_row(asset)
    thumbnail = asset.thumbnail
    { id: asset.id, title: asset.title, filename: asset.filename, kind: asset.kind, byte_size: asset.byte_size, url: asset.url,
      thumbnail_url: (Rails.application.routes.url_helpers.rails_storage_proxy_path(thumbnail, only_path: true) if thumbnail) }
  end

  def asset(asset) = asset_row(asset).merge(tag_list: asset.tag_list, can_remove: can_remove?(asset))

  def user(user)
    user.slice(:id, :login, :email, :filter).merge(
      enabled: user.enabled?, global_admin: user.admin?, site_admin: @site.memberships.exists?(user_id: user.id, admin: true),
      can_edit: user.manageable_by?(@user, @site), current: user == @user
    )
  end

  def event(event)
    { id: event.id, mode: event.mode, title: event.title, actor: event.actor, article_id: event.article_id, created_at: event.created_at,
      text: Nokogiri::HTML5.fragment(event.body.to_s).text.squish.truncate(140) }
  end

  def site(site) = site.slice(:id, :title, :subtitle, :host, :email, :timezone).merge(current: site == @site)
  def settings(site) = site.slice(*SITE_FIELDS)
  def redirect(redirect) = redirect.slice(:id, :source, :target, :automatic)
end
