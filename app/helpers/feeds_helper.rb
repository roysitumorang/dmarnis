module FeedsHelper
  # Feed readers have no base URL, so site-relative links are made absolute
  # and pictures keep only their plain address.
  def absolute_html(html)
    html.to_s.gsub(ResponsiveImages::TAG) { |tag| tag.gsub(/\s(?:srcset|sizes|loading|decoding|style)="[^"]*"/, "") }
        .gsub(/(\s(?:href|src)=["'])\/(?!\/)/) { "#{$1}#{canonical_base_url}/" }
  end

  def feed_id(record, time) = "tag:#{site.host},#{time.utc.to_date.iso8601}:#{record.class.name.downcase}/#{record.id}"
end
