module LiquidSupport
  module Filters
    DATE_FORMATS = {
      "standard" => "%B %-d, %Y @ %-I:%M %p", "stub" => "%B %-d", "time_only" => "%-I:%M %p", "plain" => "%B %-d %-I:%M %p",
      "mdy" => "%B %-d, %Y", "my" => "%B %Y", "short" => "%-d %b %H:%M", "long" => "%B %-d, %Y %H:%M", "db" => "%Y-%m-%d %H:%M:%S"
    }.freeze

    def h(value) = ERB::Util.html_escape(value.to_s).to_str
    def escape_html(value) = h(value)

    def pluralize(count, singular, plural = nil)
      "#{count.to_i} #{count.to_i == 1 ? singular : (plural || singular.to_s.pluralize)}"
    end

    def word_count(text) = ActionController::Base.helpers.strip_tags(text.to_s).split.size
    def textilize(text) = TextFilter.render(text.to_s, "textile")
    def markdownify(text) = TextFilter.render(text.to_s, "markdown")

    def format_date(date, format = "standard", ordinalized = false)
      return "" if date.nil?

      time = parse_date(date)
      pattern = DATE_FORMATS.fetch(format.to_s, format.to_s)
      pattern = pattern.gsub("%-d", time.day.ordinalize) if ordinalized
      time.strftime(pattern)
    end

    def strftime(date, format) = date && parse_date(date).strftime(format.to_s)
    def index(array, position = 0) = array.respond_to?(:to_ary) ? array[position.to_i] : nil
    def contains(source, text) = source.to_s.include?(text.to_s)

    def assign_to(value, name)
      @context[name.to_s] = value
      nil
    end

    def assign_to_global(value, name)
      @context.scopes.last[name.to_s] = value
      nil
    end

    # ---- finding content ----

    def section(path) = site_drop.sections.find { |section| section.path == path.to_s }
    def child_sections(parent) = sections_below(parent) { |rest| rest.exclude?("/") }
    def descendant_sections(parent) = sections_below(parent) { true }

    def latest_articles(source, limit = nil) = source.send(:articles_limited, limit&.to_i)
    def latest_article(source) = latest_articles(source, 1).first
    def latest_comments(source, limit = nil) = source.send(:comments_limited, limit&.to_i)

    def next_article(article, section = nil) = article.record.next(section&.record)&.to_liquid
    def previous_article(article, section = nil) = article.record.previous(section&.record)&.to_liquid

    def monthly_articles(section, date = nil)
      date = parse_date(date)
      section.record.articles.published.in_month(date.year, date.month).newest_first.includes(:user, :tags).map { |a| a.to_liquid(mode: :single) }
    end

    def tagged_articles(tags) = tagged(site_drop.record.articles, tags)
    def tagged_articles_in_section(tags, section) = tagged(section.record.articles, tags)

    def find_asset(article, label)
      article.record.assets.find_by(assigned_assets: { label: label.to_s })&.to_liquid
    end

    def assets_by_type(type, source = nil)
      assets_of(source).of_kind(type).newest_first.map(&:to_liquid)
    end

    def tagged_assets(tags, source = nil)
      assets_of(source).tagged_with(tags).newest_first.map(&:to_liquid)
    end

    private

    def site_drop = @context["site"]

    def parse_date(date)
      case date
      when nil, "" then Time.now.utc
      when Time, Date, DateTime, ActiveSupport::TimeWithZone then date
      when /\A\d{4}-\d{1,2}\z/ then Time.utc(*date.split("-").map(&:to_i))
      else Time.zone.parse(date.to_s) || Time.now.utc
      end
    end

    def sections_below(parent)
      path = parent.is_a?(SectionDrop) ? parent.path : parent.to_s
      prefix = path.empty? ? "" : "#{path}/"
      site_drop.sections.select { |s| s.path != path && s.path.start_with?(prefix) && yield(s.path.delete_prefix(prefix)) }
    end

    def tagged(articles, tags)
      articles.published.tagged_with(tags).newest_first.includes(:user, :tags).map(&:to_liquid)
    end

    def assets_of(source) = (source || site_drop).record.assets.with_attached_file
  end
end
