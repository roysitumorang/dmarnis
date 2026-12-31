class Comment < ApplicationRecord
  include Trashable

  belongs_to :site, touch: true
  belongs_to :article
  belongs_to :user, optional: true
  has_one :event, dependent: :delete

  normalizes :author, :author_email, with: ->(value) { value.strip }
  normalizes :author_url, with: ->(value) { normalize_url(value) }

  before_validation :inherit_from_article, on: :create
  validates :author, presence: true, length: { maximum: 100 }
  validates :body, presence: true, length: { maximum: 50_000 }
  validates :author_ip, presence: true
  validates :author_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

  before_save { self.body_html = TextFilter.render_untrusted(body, filter) if new_record? || body_changed? || filter_changed? }
  after_save :record_event, if: :approved?
  after_save :refresh_article
  after_destroy :refresh_article

  scope :approved, -> { where(approved: true) }
  scope :unapproved, -> { where(approved: false) }
  scope :on_kept_articles, -> { where(article_id: Article.kept.select(:id)) }
  scope :oldest_first, -> { order(:created_at, :id) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  # Only http(s) links survive, so a comment can't smuggle in a javascript: URL.
  def self.normalize_url(value)
    text = value.to_s.strip
    return if text.empty?

    text = "https://#{text}" unless text.match?(/\A[a-z][a-z0-9+.\-]*:/i)
    uri = URI.parse(text)
    uri.to_s if uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    nil
  end

  # Nobody has edited or moderated it since it arrived.
  def untouched? = !approved? && updated_at == created_at

  def approve! = update!(approved: true)
  def unapprove! = transaction { event&.delete; update!(approved: false) }

  private

  def after_trash_change
    super
    refresh_article
  end

  def inherit_from_article
    return unless article

    self.site = article.site
    self.filter = article.site.filter
  end

  def record_event
    return unless saved_change_to_approved? || previously_new_record?

    Event.find_or_create_by!(comment: self) do |event|
      event.assign_attributes(site:, article:, user:, author:, mode: "comment", title: article.title, body:)
    end
  end

  def refresh_article = article.refresh_comments_count!
end
