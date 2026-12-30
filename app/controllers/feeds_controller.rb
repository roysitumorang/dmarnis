class FeedsController < XmlController
  LIMIT = 15

  def show
    *segments, name = params[:path].split("/")
    return not_found unless name&.end_with?(".xml")

    section = site.sections.find_by(path: segments.join("/")) unless name == "all_comments.xml"
    return not_found unless section || name == "all_comments.xml"
    return unless stale?(etag: [ site.content_version, canonical_base_url, params[:path] ])

    case name
    when "all_comments.xml" then feed "All comments", comments: site.comments.approved
    when "comments.xml" then feed "Comments in #{section.name}", comments: section.comments
    else feed section.home? ? nil : section.name, articles: section.articles.published
    end
  end

  # An article's own feeds: <article address>/comments.xml and /changes.xml
  def article
    result = Dispatcher.call(site, "#{params[:path]}/#{params[:feed]}.xml")
    return redirect_to(result.args.first, status: :moved_permanently, allow_other_host: true) if result.action == :redirect
    return not_found unless %i[comments_feed changes_feed].include?(result.action) && (@article = site.find_article(**result.args.first))

    if result.action == :comments_feed
      feed "Comments on #{@article.title}", comments: @article.comments.approved, limit: 50
    else
      @versions = @article.versions.public_history.includes(:updater)
      render :changes, formats: :xml
    end
  end

  private

  def feed(title, articles: nil, comments: nil, limit: LIMIT)
    @articles = articles&.newest_first&.includes(:user, :tags, :sections)&.limit(limit)
    @comments = comments&.newest_first&.includes(:article)&.limit(limit)
    render :show, formats: :xml, locals: { title: }
  end
end
