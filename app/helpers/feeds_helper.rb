module FeedsHelper
  # Feed readers have no base URL, so site-relative links are made absolute.
  def absolute_html(html)
    html.to_s.gsub(/(\s(?:href|src)=["'])\/(?!\/)/) { "#{$1}#{request.base_url}/" }
  end

  def feed_id(record, time) = "tag:#{site.host},#{time.utc.to_date.iso8601}:#{record.class.name.downcase}/#{record.id}"
end
