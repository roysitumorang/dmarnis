# Renders a public page: picks the template and layout, then runs Liquid.
class PageRenderer
  def initialize(site, base_url:, path: "/", noindex: false)
    @site = site
    @base_url = base_url
    @path = path
    @noindex = noindex
  end

  def render(type, section: nil, assigns: {})
    theme = @site.theme
    template_choice, layout_choice =
      case type
      when :section then [ section&.template, section&.layout ]
      when :page then [ section&.template || "page", section&.layout ]
      when :archive then [ section&.archive_template, section&.layout ]
      when :tag then [ nil, @site.tag_layout ]
      else [ nil, (section || @site.home_section)&.layout ]
      end
    base = type == :page ? :single : type
    drops = { "site" => @site.to_liquid(section), "section" => section&.to_liquid(current: true), "mode" => type.to_s }
    html = theme.render(theme.template_for(base, template_choice), theme.template_for(:layout, layout_choice),
                 drops.merge(assigns), { site: @site })
    PageMeta.new(@site, base_url: @base_url, path: @path, noindex: @noindex, type:, section:, article: assigns["article"]&.record).insert_into(html)
  end

  # Themes can override short messages with e.g. templates/__thanks_for_comment.liquid.
  def message(name, default)
    file = @site.theme.find("__#{name}.liquid")
    file ? @site.theme.render(file, nil, { "site" => @site.to_liquid }, { site: @site }) : default
  end
end
