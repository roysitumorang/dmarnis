class Article < ApplicationRecord
  include Taggable

  VERSION_LIMIT = 5
  VERSIONED = %w[title excerpt body].freeze
  TRASH_DAYS = 30

  belongs_to :site, touch: true
  belongs_to :user
  belongs_to :updater, class_name: "User", optional: true

  has_many :assigned_sections, dependent: :delete_all
  has_many :sections, -> { order(:name) }, through: :assigned_sections
  has_many :assigned_assets, -> { order(:position) }, dependent: :delete_all
  has_many :assets, through: :assigned_assets
  has_many :comments, dependent: :delete_all
  has_many :events, dependent: :delete_all
  has_many :versions, -> { order(version: :desc) }, class_name: "ArticleVersion", dependent: :delete_all
  has_many :autosaves, dependent: :delete_all

  # Set to save an edit without recording a new revision.
  attr_accessor :skip_revision

  before_validation :assign_permalink
  validates :title, presence: true
  validates :permalink, format: { with: /\A[\w\-]+\z/ }, uniqueness: { scope: :site_id, conditions: -> { kept } }
  validates :meta_description, length: { maximum: 300 }
  validates :filter, inclusion: { in: ->(_) { TextFilter.keys } }
  validates :comment_age, numericality: { only_integer: true, greater_than_or_equal_to: -1 }

  before_save :render_html
  before_save :bump_version, if: :revision_needed?
  after_save :record_revision, if: :saved_change_to_version?
  after_save :keep_old_addresses
  after_commit :prepare_images, on: %i[create update]

  scope :kept, -> { where(deleted_at: nil) }
  scope :trashed, -> { where.not(deleted_at: nil) }
  scope :published, -> { kept.where(published_at: ..Time.current) }
  scope :drafts, -> { kept.where(published_at: nil) }
  scope :newest_first, -> { order(published_at: :desc, id: :desc) }
  scope :in_month, ->(year, month) {
    from = Time.utc(year, month)
    where(published_at: from...from.next_month)
  }
  scope :search, ->(query) {
    where("articles.search_vector @@ websearch_to_tsquery('simple', :query) OR articles.title ILIKE :like",
          query: query.to_s, like: "%#{sanitize_sql_like(query.to_s)}%")
  }

  def self.purge_trash(site = nil)
    scope = trashed.where(deleted_at: ...TRASH_DAYS.days.ago)
    scope = scope.where(site:) if site
    scope.find_each(&:destroy!)
  end

  def trashed? = deleted_at.present?
  def published? = persisted? && !trashed? && published_at.present? && published_at <= Time.current
  def status = published? ? :published : (published_at ? :scheduled : :draft)

  def accept_comments?
    published? && comment_age > -1 && (comment_age.zero? || comments_expire_at.future?)
  end

  def comments_expire_at = (published_at || Time.current) + comment_age.days

  # Permalink dates are in UTC, so changing a site's time zone never breaks links.
  def permalink_date = (published_at || Time.current).utc

  # Refreshes stored HTML after the way it is produced has changed.
  def rerender!
    build_html
    update_columns(body_html:, excerpt_html:)
    prepare_images(force: true)
  end

  def trash!
    transaction do
      update_columns(deleted_at: Time.current)
      site.touch
    end
  end

  # Another article may have taken the permalink meanwhile; then a new one is made.
  def restore!
    self.deleted_at = nil
    self.permalink = nil if site.articles.exists?(permalink:)
    transaction do
      save!
      claim_addresses!
    end
  end

  # Where the article can be read: its permalink, and its place in paged sections.
  def addresses = addresses_for(permalink, published_at)

  # An old article's automatic redirect must not hide this one.
  def claim_addresses!
    return if published_at.nil?

    site.redirects.automatic.where(source: addresses.map { |path| path.delete_prefix("/") }).delete_all
  end

  def next(section = nil) = neighbour(section, 1)
  def previous(section = nil) = neighbour(section, -1)

  def podcast
    assets.with_attached_file.find_by(assigned_assets: { label: "podcast" })
  end

  def refresh_comments_count!
    self.class.where(id:).update_all(<<~SQL.squish)
      comments_count = (SELECT count(*) FROM comments WHERE comments.article_id = articles.id AND comments.approved)
    SQL
  end

  def to_liquid(mode: :list, page: false) = ArticleDrop.new(self, mode:, page:)

  private

  def assign_permalink
    return if permalink.present? || title.blank?

    base = title.parameterize.presence || "article"
    taken = self.class.kept.where(site_id:).where("permalink LIKE ?", "#{self.class.sanitize_sql_like(base)}%").pluck(:permalink).to_set
    candidate = base
    number = 1
    candidate = "#{base}-#{number += 1}" while taken.include?(candidate)
    self.permalink = candidate
  end

  def render_html
    return unless new_record? || filter_changed? || body_changed? || excerpt_changed?

    build_html
  end

  def build_html
    self.body_html = ResponsiveImages.process(TextFilter.render(body, filter))
    self.excerpt_html = ResponsiveImages.process(TextFilter.render(excerpt, filter))
  end

  def prepare_images(force: false)
    return unless force || saved_change_to_body_html? || saved_change_to_excerpt_html?

    (ResponsiveImages.blobs_in(body_html) | ResponsiveImages.blobs_in(excerpt_html)).each { |blob| PrepareImagesJob.perform_later(blob) }
  end

  def revision_needed? = new_record? || (!skip_revision && VERSIONED.intersect?(changed))
  def bump_version = self.version += 1

  def record_revision
    versions.create!(version:, updater:, title:, excerpt:, body:, filter:, published_at:)
    versions.where(version: ..(version - VERSION_LIMIT)).delete_all
    events.create!(site:, user: updater || user, mode: version == 1 ? "publish" : "edit", title:, body: excerpt.presence || body)
  end

  def addresses_for(permalink, published_at)
    copy = Permalink::Address.new(id:, permalink:, published_at:)
    [ site.article_path(copy), *sections.select(&:paged?).map { |section| section.url_path(permalink) } ]
  end

  # Links to a public article keep working when its permalink or date changes.
  def keep_old_addresses
    return if trashed? || !(saved_change_to_permalink? || saved_change_to_published_at?)

    was = published_at_before_last_save
    if !previously_new_record? && was && was <= Time.current && published?
      addresses_for(permalink_before_last_save, was).zip(addresses) { |old, new| Redirect.moved(site, old, new) }
    end
    claim_addresses!
  end

  def neighbour(section, step)
    section ||= sections.first
    return if published_at.nil? || (section && !sections.include?(section))

    if section&.paged?
      ids = section.ordered_articles.pluck(:id)
      index = ids.index(id)&.+(step)
      return index && index >= 0 && ids[index] ? self.class.find(ids[index]) : nil
    end

    scope = (section ? section.articles : site.articles).published
    if step.positive?
      scope.where("(articles.published_at, articles.id) > (?, ?)", published_at, id).order(:published_at, :id).first
    else
      scope.where("(articles.published_at, articles.id) < (?, ?)", published_at, id).newest_first.first
    end
  end
end
