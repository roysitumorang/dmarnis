module PublicPages
  extend ActiveSupport::Concern

  included do
    rescue_from Liquid::Error, Theme::Error, with: :theme_is_broken
  end

  private

  def renderer = @renderer ||= PageRenderer.new(site, base_url: canonical_base_url, path: "/#{params[:path]}")

  def render_theme(type, section: nil, assigns: {}, status: :ok)
    render html: renderer.render(type, section:, assigns:).html_safe, layout: false, status:
  end

  def render_not_found
    render_theme(:error, status: :not_found)
  rescue Theme::Error
    not_found
  end

  def theme_is_broken(error)
    logger.error("Theme \"#{site.theme.name}\" of #{site.host} is broken: #{error.message}")
    render file: Rails.public_path.join("500.html"), layout: false, status: :internal_server_error
  end

  def render_article(article, preview: nil, **assigns)
    drop = ArticleDrop.new(article, mode: :single, preview:)
    render_theme(:single, assigns: { "article" => drop, "articles" => [ drop ], **assigns.stringify_keys })
  end
end
