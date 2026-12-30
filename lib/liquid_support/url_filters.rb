module LiquidSupport
  # Link filters take optional positional arguments: text, title, id, class, rel.
  module UrlFilters
    LINK_ARGUMENTS = %i[text title id class rel].freeze

    def link_to_article(article, *args) = link(article.url, article.title, args)
    def link_to_comments(article, *args) = link("#{article.url}#comments", pluralize(article.comments_count, "comment"), args)
    def link_to_tag(tag, *args) = link(tag_url(tag), tag, args, rel: "tag")
    def link_to_section(section, *args) = link(section.url, section.name, args, selected: section == @context["section"])

    def link_to_page(page, section = nil, *args)
      link(page_url(page, section), page.title, args, selected: page == @context["article"])
    end

    def link_to_month(section, date = nil, format = "my", *args) = link(monthly_url(section, date), format_date(parse_date(date), format), args)

    def link_to_search_result(article, *args)
      current = @context["section"]
      current&.is_paged ? link_to_page(article, current, *args) : link_to_article(article, *args)
    end

    def linked_section_list(article, separator = ", ") = article.sections.map { |section| link_to_section(section) }.join(separator)
    def linked_tag_list(article, separator = ", ") = article.tags.map { |tag| link_to_tag(tag) }.join(separator)

    def page_url(page, section = nil)
      section ||= @context["section"]
      page.is_page_home ? section.url : [ section.url.chomp("/"), page.permalink ].join("/")
    end

    def archive_url(section, *pieces) = [ section.url.chomp("/"), section.archive_path, *pieces ].join("/")

    def monthly_url(section, date = nil)
      date = parse_date(date)
      archive_url(section, date.year, date.month)
    end

    def tag_url(*tags) = site_drop.record.tag_url(*tags.flatten)
    def search_url(query, page = nil) = h(site_drop.record.search_url(query, page))

    def stylesheet_url(name) = "/stylesheets/#{name}"
    def javascript_url(name) = "/javascripts/#{name}"
    def asset_url(name) = "/images/#{name}"

    def stylesheet(name, media = nil) = html.tag(:link, rel: "stylesheet", href: stylesheet_url(with_extension(name, ".css")), media:)
    def javascript(name) = html.content_tag(:script, "", src: javascript_url(with_extension(name, ".js")))
    def img_tag(name, alt = nil) = html.tag(:img, src: asset_url(name), alt: alt || File.basename(name.to_s, ".*").humanize)

    # {{ asset | asset_image: 'A red door' }} loads the right size for each screen.
    def asset_image(asset, alt = nil) = ResponsiveImages.tag(asset.record.file.blob, alt: alt || asset.title)

    def gravatar(comment, size = 80, default = nil)
      email = CGI.unescapeHTML(comment.author_email).strip.downcase
      return "" if email.empty?

      query = { s: size.to_i, d: default }.compact.to_query
      html.tag(:img, src: "https://www.gravatar.com/avatar/#{Digest::SHA256.hexdigest(email)}?#{query}", class: "gravatar",
                     width: size.to_i, height: size.to_i, alt: "")
    end

    def atom_feed(url, title = nil) = html.tag(:link, rel: "alternate", type: "application/atom+xml", href: url, title: title.presence)
    def all_comments_feed(title = nil) = atom_feed("/feed/all_comments.xml", title.presence || "All comments")
    def articles_feed(section, title = nil) = atom_feed(section_feed(section, "atom.xml"), title.presence || "Articles in #{section.name}")
    def changes_feed(article, title = nil) = atom_feed(article.changes_feed_url, title.presence || "Changes to #{article.title}")

    def comments_feed(source, title = nil)
      if source.is_a?(SectionDrop)
        atom_feed(section_feed(source, "comments.xml"), title.presence || "Comments in #{source.name}")
      else
        atom_feed(source.comments_feed_url, title.presence || "Comments on #{source.title}")
      end
    end

    private

    def html = ActionController::Base.helpers
    def with_extension(name, extension) = name.to_s.include?(".") ? name.to_s : "#{name}#{extension}"
    def section_feed(section, name) = [ "/feed", section.path.presence, name ].compact.join("/")

    def link(url, default_text, args, selected: false, **defaults)
      options = defaults.merge(LINK_ARGUMENTS.zip(args).to_h.compact_blank)
      text = options.delete(:text) || default_text
      options[:class] = [ options[:class], ("selected" if selected) ].compact.join(" ").presence
      html.content_tag(:a, text.to_s, href: url, **options)
    end
  end
end
