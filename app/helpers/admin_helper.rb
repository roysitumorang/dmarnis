module AdminHelper
  def nav_link(label, path, *controllers)
    link_to label, path, "aria-current": ("page" if controllers.include?(controller_name))
  end

  def field(form, name, label = nil, hint: nil, &block)
    id = "#{form.field_id(name)}_hint"
    tag.div(class: "field") do
      safe_join([ form.label(name, label), capture(hint ? { "aria-describedby": id } : {}, &block), (tag.small(hint, id:) if hint) ].compact)
    end
  end

  def template_options(files, blank)
    [ [ blank, "" ] ] + files.map { |file| file.basename.to_s }.reject { |name| name.start_with?("_") }
  end

  def comment_age_options
    [ [ "Never allow comments", -1 ], [ "Always allow comments", 0 ], [ "Close after 1 day", 1 ], [ "Close after 1 week", 7 ],
      [ "Close after 30 days", 30 ], [ "Close after 90 days", 90 ] ]
  end

  def time_zone_options = TZInfo::Timezone.all_identifiers

  def article_status(article)
    case article.status
    when :draft then tag.span("Draft", class: "badge badge-draft")
    when :scheduled then tag.span("Scheduled", class: "badge badge-draft")
    end
  end

  def when_text(time) = time ? time_tag(time, l(time, format: :short)) : ""

  def pager(page)
    return if page.pages == 1

    link = ->(label, number) { number ? link_to(label, url_for(request.query_parameters.merge(page: number))) : tag.span(label) }
    tag.nav(safe_join([ link["Newer", page.previous_page], tag.span("Page #{page.page} of #{page.pages}"), link["Older", page.next_page] ]), class: "pager", "aria-label": "Pages")
  end

  def asset_thumbnail(asset, size = :thumb)
    variant = asset.thumbnail(size)
    return image_tag(rails_storage_proxy_path(variant, only_path: true), alt: "", loading: "lazy") if variant

    tag.span(File.extname(asset.filename).delete(".").upcase.presence || "FILE", class: "file-type")
  end
end
