class Site < ApplicationRecord
  has_many :sections, -> { ordered }, dependent: :destroy
  # Everything about an article in the trash is hidden, so the plain associations
  # leave it out. Deleting the site goes through all_articles.
  has_many :all_articles, class_name: "Article", dependent: :destroy
  has_many :articles, -> { kept }
  has_many :comments, -> { on_kept_articles }
  has_many :assets, dependent: :destroy
  has_many :events, -> { on_kept_articles }
  has_many :autosaves, dependent: :delete_all
  has_many :memberships, dependent: :delete_all
  has_many :members, through: :memberships, source: :user
  has_many :redirects, dependent: :delete_all

  normalizes :host, with: ->(value) { value.strip.downcase }
  normalizes :permalink_style, :search_path, :tag_path, with: ->(value) { value.strip.downcase.gsub(%r{\A/+|/+\z}, "") }
  normalizes :tag_layout, :akismet_key, :akismet_url, with: ->(value) { value.strip.presence }

  validates :title, presence: true
  validates :host, format: { with: /\A[a-z0-9]([a-z0-9\-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9\-]*[a-z0-9])?)*\z/ }, uniqueness: true
  validates :search_path, :tag_path, format: { with: /\A[\w\-]+\z/ }
  validates :timezone, inclusion: { in: ->(_) { TZInfo::Timezone.all_identifiers } }
  validates :filter, inclusion: { in: ->(_) { TextFilter.keys } }
  validates :articles_per_page, numericality: { only_integer: true, in: 1..100 }
  validates :comment_age, numericality: { only_integer: true, greater_than_or_equal_to: -1 }
  validate :permalink_style_is_usable

  after_create { sections.create!(name: "Home", path: "") }
  after_create_commit :install_default_theme
  after_destroy_commit { FileUtils.rm_rf(themes_path) }

  # Falls back to the oldest site, so a single-site install works on any host name.
  def self.for_host(host)
    find_by(host: host.to_s.downcase.delete_prefix("www.")) || find_by(host: host.to_s.downcase) || order(:id).first
  end

  def home_section = sections.find(&:home?)
  def users = User.for_site(self)
  def accept_comments? = comment_age > -1
  def akismet? = akismet_key.present? && akismet_url.present?
  def tags = Tag.where(id: Tagging.where(taggable: articles.published).select(:tag_id)).order(:name)

  def reorder_sections!(ids)
    transaction do
      ids.each_with_index { |id, index| sections.where(id:).update_all(position: index) }
      touch
    end
  end

  def find_article(id: nil, permalink: nil, year: nil, month: nil, day: nil)
    scope = articles.published
    scope = scope.where(id:) if id
    scope = scope.where(permalink:) if permalink
    if year
      from = Time.utc(year, month || 1, day || 1)
      scope = scope.where(published_at: from...(day ? from + 1.day : month ? from.next_month : from.next_year))
    end
    scope.newest_first.first
  rescue ArgumentError # e.g. month 13
    nil
  end

  # The one address search engines should use for an article.
  def canonical_path(article)
    section = article.sections.select(&:paged?).min_by { |candidate| [ candidate.name, candidate.id ] } or return article_path(article)
    section.url_path(section.ordered_articles.first == article ? nil : article.permalink)
  end

  def article_path(article) = Permalink.new(permalink_style).build(article)
  def tag_url(*names) = [ "", tag_path, *names.map { |name| ERB::Util.url_encode(name.to_s) } ].join("/")
  def search_url(query, page = nil) = "/#{search_path}?#{{ q: query, page: }.compact.to_query}"

  # Changes whenever public pages may look different. Scheduled articles go live
  # without a write, so the newest published time has to be part of it.
  def content_version
    [ id, updated_at.to_f, articles.published.maximum(:published_at).to_f ]
  end

  # ---- themes ----

  def themes_path = Pathname(Rails.configuration.x.themes_root).join("site-#{id}")

  def themes
    return [] unless themes_path.directory?

    themes_path.children.select(&:directory?).sort.map { |path| Theme.new(path) }
  end

  def theme
    find_theme(current_theme) || themes.first || install_default_theme
  end

  def find_theme(name)
    return unless name.to_s.match?(Theme::NAME)

    path = themes_path.join(name)
    Theme.new(path) if path.directory?
  end

  def activate_theme!(theme) = update!(current_theme: theme.name)

  def install_default_theme
    target = themes_path.join("default")
    unless target.exist?
      FileUtils.mkdir_p(themes_path)
      FileUtils.cp_r(Rails.root.join("themes/default"), target)
    end
    Theme.new(target)
  end

  def to_liquid(section = nil) = SiteDrop.new(self, section)

  private

  def permalink_style_is_usable
    Permalink.new(permalink_style).errors.each { |message| errors.add(:permalink_style, message) }
  end
end
