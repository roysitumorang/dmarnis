class Site < ApplicationRecord
  include Trashable

  # What is in the trash is hidden, so the plain associations leave it out.
  # Deleting the site for good goes through the all_ ones, and foreign keys.
  has_many :all_sections, class_name: "Section", dependent: :destroy
  has_many :sections, -> { kept.ordered }
  has_many :all_articles, class_name: "Article", dependent: :destroy
  has_many :articles, -> { kept }
  has_many :comments, -> { kept.on_kept_articles }
  has_many :all_assets, class_name: "Asset", dependent: :destroy
  has_many :assets, -> { kept }
  has_many :events, -> { visible }
  has_many :autosaves, dependent: :delete_all
  has_many :memberships, dependent: :delete_all
  has_many :members, through: :memberships, source: :user
  has_many :redirects, -> { kept }

  normalizes :host, with: ->(value) { value.strip.downcase }
  normalizes :permalink_style, :search_path, :tag_path, with: ->(value) { value.strip.downcase.gsub(%r{\A/+|/+\z}, "") }
  normalizes :akismet_key, :akismet_url, with: ->(value) { value.strip.presence }

  validates :title, presence: true
  validates :host, format: { with: /\A[a-z0-9]([a-z0-9\-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9\-]*[a-z0-9])?)*\z/ }, uniqueness: { conditions: -> { kept } }
  validates :search_path, :tag_path, format: { with: /\A[\w\-]+\z/ }
  validates :timezone, inclusion: { in: ->(_) { TZInfo::Timezone.all_identifiers } }
  validates :filter, inclusion: { in: ->(_) { TextFilter.keys } }
  validates :articles_per_page, numericality: { only_integer: true, in: 1..100 }
  validates :comment_age, numericality: { only_integer: true, greater_than_or_equal_to: -1 }
  validate :permalink_style_is_usable

  after_create { sections.create!(name: "Home", path: "") }

  # Falls back to the oldest site, so a single-site install works on any host name.
  def self.for_host(host)
    kept.find_by(host: host.to_s.downcase.delete_prefix("www.")) || kept.find_by(host: host.to_s.downcase) || kept.order(:id).first
  end

  def home_section = sections.find(&:home?)
  def users = User.for_site(self)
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

  private

  def after_trash_change = nil

  def permalink_style_is_usable
    Permalink.new(permalink_style).errors.each { |message| errors.add(:permalink_style, message) }
  end
end
