# The tags and filters available to theme templates.
module LiquidSupport
  def self.environment
    @environment ||= Liquid::Environment.build(error_mode: :lax) do |env|
      env.register_filter(LiquidSupport::Filters)
      env.register_filter(LiquidSupport::UrlFilters)
      env.register_tag("commentform", LiquidSupport::CommentForm)
      env.register_tag("head", LiquidSupport::Head)
      env.register_tag("textile", LiquidSupport::Textile)
    end
  end
end
