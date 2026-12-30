class Section < ApplicationRecord
  include Trashable

  # First parts of addresses that mean something else.
  RESERVED = %w[admin account api rails feed up _app].freeze
  PATH_FORMAT = %r{\A[\w\-]+(/[\w\-]+)*\z}

  belongs_to :site, touch: true
  has_many :assigned_sections, dependent: :delete_all
  has_many :articles, -> { kept }, through: :assigned_sections

  normalizes :path, with: ->(value) { value.strip.downcase.gsub(%r{\A/+|/+\z}, "") }
  normalizes :archive_path, with: ->(value) { value.strip.downcase }

  before_validation :assign_defaults, on: :create

  validates :name, presence: true
  validates :path, uniqueness: { scope: :site_id, case_sensitive: false, conditions: -> { kept } }
  validates :path, format: { with: PATH_FORMAT }, unless: :home?
  validate { errors.add(:path, "can't start with #{path.to_s.split('/').first}") if RESERVED.include?(path.to_s.split("/").first) }
  validates :archive_path, format: { with: /\A[\w\-]+\z/ }
  validates :articles_per_page, numericality: { only_integer: true, in: 1..100 }
  validate :home_stays_home, on: :update
  before_destroy :keep_home, unless: :destroyed_by_association

  scope :ordered, -> { order(:position, :id) }

  def self.permalink_for(name)
    name.to_s.split("/").map(&:parameterize).reject(&:blank?).join("/")
  end

  def home? = path.blank?
  def blog? = !paged?
  def url_path(permalink = nil) = "/#{[ path.presence, permalink ].compact.join('/')}"

  # Pages follow their manual order; blog entries are newest first.
  def ordered_articles
    paged? ? articles.published.order("assigned_sections.position", "articles.id") : articles.published.newest_first
  end

  def comments
    Comment.kept.approved.on_kept_articles.where(article_id: assigned_sections.select(:article_id)).newest_first
  end

  def reorder_articles!(ids)
    transaction do
      ids.each_with_index { |id, index| assigned_sections.where(article_id: id).update_all(position: index) }
      site.touch
    end
  end

  def trash!
    raise ActiveRecord::RecordInvalid, self if home? && errors.add(:base, "The home section can't be deleted")

    super
  end

  private

  def assign_defaults
    self.path = self.class.permalink_for(name) if path.blank? && site&.sections&.where(path: "")&.exists?
    self.position = (site&.sections&.maximum(:position) || -1) + 1 if position.to_i.zero?
  end

  def home_stays_home
    errors.add(:path, "of the home section can't be changed") if path_changed? && path_was.blank?
  end

  def keep_home
    return unless home?

    errors.add(:base, "The home section can't be deleted")
    throw :abort
  end
end
