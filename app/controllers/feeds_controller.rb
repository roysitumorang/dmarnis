class FeedsController < ApplicationController
  LIMIT = 15

  def show
    *segments, name = params[:path].split("/")
    return not_found unless name&.end_with?(".xml")

    section = site.sections.find_by(path: segments.join("/")) unless name == "all_comments.xml"
    return not_found unless section || name == "all_comments.xml"

    return unless stale?(etag: [ site.content_version, params[:path] ])

    case name
    when "all_comments.xml" then feed "All comments", comments: site.comments.approved
    when "comments.xml" then feed "Comments in #{section.name}", comments: section.comments
    else feed section.home? ? nil : section.name, articles: section.articles.published
    end
  end

  private

  def feed(title, articles: nil, comments: nil)
    @articles = articles&.newest_first&.includes(:user, :tags, :sections)&.limit(LIMIT)
    @comments = comments&.newest_first&.includes(:article)&.limit(LIMIT)
    render :show, formats: :xml, locals: { title: }
  end
end
