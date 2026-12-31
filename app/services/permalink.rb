# Builds and recognises article URLs from a site's permalink style,
# e.g. ":year/:month/:day/:permalink".
class Permalink
  UUID = '\h{8}-\h{4}-\h{4}-\h{4}-\h{12}'
  VARIABLES = { "year" => '\d{4}', "month" => '\d{1,2}', "day" => '\d{1,2}', "permalink" => '[\w\-]+', "id" => UUID }.freeze
  VARIABLE = /\A:([a-z]+)\z/
  SUFFIX = "(?:/(?<suffix>comments\\.xml|changes\\.xml|comments(?:/(?<comment_id>#{UUID}))?))?"

  Match = Data.define(:params, :suffix, :comment_id)

  # The parts of an article an address is made of.
  Address = Data.define(:id, :permalink, :published_at) do
    def permalink_date = (published_at || Time.current).utc
  end

  def initialize(style)
    @pieces = style.to_s.split("/", -1)
  end

  def build(article)
    date = article.permalink_date
    "/" + @pieces.map { |piece|
      case piece[VARIABLE, 1]
      when "year", "month", "day" then date.public_send(piece.delete(":"))
      when "permalink" then article.permalink
      when "id" then article.id
      else piece
      end
    }.join("/")
  end

  def recognize(path)
    match = regexp.match(path) or return
    captures = match.named_captures.symbolize_keys
    Match.new(params: captures.except(:suffix, :comment_id).compact, suffix: captures[:suffix]&.sub(%r{/.*}, ""),
              comment_id: captures[:comment_id])
  end

  def errors
    names = @pieces.filter_map { |piece| piece[VARIABLE, 1] }
    list = []
    list << "can't have blank parts" if @pieces.any?(&:blank?)
    (names - VARIABLES.keys).each { |name| list << "can't contain :#{name}" }
    list << "can't use a variable twice" if names.uniq.size != names.size
    list << "must contain :permalink or :id" unless names.intersect?(%w[permalink id])
    list << "must contain :year when it uses :month or :day" if names.intersect?(%w[month day]) && !names.include?("year")
    list << "must contain :month when it uses :day" if names.include?("day") && !names.include?("month")
    list
  end

  private

  def regexp
    @regexp ||= begin
      pattern = @pieces.map { |piece|
        name = piece[VARIABLE, 1]
        VARIABLES.key?(name) ? "(?<#{name}>#{VARIABLES[name]})" : Regexp.escape(piece)
      }.join("/")
      Regexp.new("\\A#{pattern}#{SUFFIX}\\z")
    end
  end
end
