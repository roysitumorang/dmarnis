# Decides what a public URL means for a site. Order matters: redirects, article
# permalinks, tags, search, and finally the deepest section matching the path.
class Dispatcher
  Result = Data.define(:action, :section, :args) do
    def initialize(action:, section: nil, args: []) = super
  end

  YEAR = /\A\d{4}\z/
  MONTH = /\A(0?[1-9]|1[0-2])\z/

  def self.call(site, path) = new(site, path).call

  def initialize(site, path)
    @site = site
    @path = path.to_s
    @segments = @path.split("/", -1)
  end

  def call
    return result(:error) if @segments.any?(&:blank?)

    redirection || permalink || tags || search || section
  end

  private

  def result(action, section = nil, *args) = Result.new(action:, section:, args:)

  def redirection
    kind, location = Redirect.resolve(@site, @path)
    case kind
    when :redirect then result(:redirect, nil, location)
    when :denied then result(:error)
    end
  end

  def permalink
    match = Permalink.new(@site.permalink_style).recognize(@path) or return
    case match.suffix
    when "comments" then match.comment_id ? result(:comment, nil, match.params, match.comment_id) : result(:comments, nil, match.params)
    when "comments.xml" then result(:comments_feed, nil, match.params)
    when "changes.xml" then result(:changes_feed, nil, match.params)
    else result(:single, nil, match.params)
    end
  end

  def tags
    result(:tags, nil, *@segments.drop(1)) if @segments.first == @site.tag_path
  end

  def search
    result(@segments.one? ? :search : :error) if @segments.first == @site.search_path
  end

  def section
    section, rest = deepest_section
    return result(:error) unless section

    if rest.first == section.archive_path
      _, year, month, *extra = rest
      return result(:error, section) if extra.any? || (year && !year.match?(YEAR)) || (month && !month.match?(MONTH))

      return result(:archives, section, *[ year, month ].compact)
    end

    if section.paged?
      rest.size > 1 ? result(:error, section) : result(:page, section, *rest)
    else
      rest.any? ? result(:error, section) : result(:list, section)
    end
  end

  def deepest_section
    by_path = @site.sections.index_by(&:path)
    @segments.size.downto(0) do |length|
      found = by_path[@segments.first(length).join("/")]
      return [ found, @segments.drop(length) ] if found
    end
    nil
  end
end
