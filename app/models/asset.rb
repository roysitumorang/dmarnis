class Asset < ApplicationRecord
  include Taggable
  include Trashable

  MAX_SIZE = 30.megabytes
  THUMBNAILS = { thumb: [ 240, 240 ], tiny: [ 100, 100 ] }.freeze
  KINDS = {
    "image" => [ "image/%" ],
    "movie" => [ "video/%" ],
    "audio" => [ "audio/%", "application/ogg" ],
    "pdf" => [ "application/pdf" ]
  }.freeze

  belongs_to :site, touch: true
  belongs_to :user, optional: true
  has_many :assigned_assets, dependent: :delete_all
  has_one_attached :file

  validate :file_present_and_small

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :of_kind, ->(kinds) {
    patterns = Array(kinds).map(&:to_s)
    known = KINDS.values_at(*(patterns & KINDS.keys)).flatten
    scope = joins(file_attachment: :blob)
    match = known.any? ? scope.where("active_storage_blobs.content_type LIKE ANY (ARRAY[?])", known) : scope.none
    next match unless patterns.include?("other")

    match.or(scope.where.not("active_storage_blobs.content_type LIKE ANY (ARRAY[?])", KINDS.values.flatten))
  }
  scope :search, ->(query) {
    like = "%#{sanitize_sql_like(query)}%"
    scope = left_joins(file_attachment: :blob)
    scope.where("assets.title ILIKE :like OR active_storage_blobs.filename ILIKE :like", like:)
         .or(scope.where(id: tagged_with(query).select(:id)))
  }

  delegate :content_type, :byte_size, to: :file

  def url = Rails.application.routes.url_helpers.rails_storage_proxy_path(file, only_path: true)
  def filename = file.filename.to_s
  def title = super.presence || filename
  def kind = KINDS.find { |_, patterns| patterns.any? { |p| File.fnmatch(p.tr("%", "*"), content_type.to_s) } }&.first || "other"
  def width = file.metadata["width"]
  def height = file.metadata["height"]

  KINDS.each_key { |name| define_method(:"#{name}?") { kind == name } }
  def other? = kind == "other"

  def thumbnail(size = :thumb)
    file.variant(resize_to_limit: THUMBNAILS.fetch(size)) if file.variable?
  end

  private

  def file_present_and_small
    return errors.add(:file, "must be chosen") unless file.attached?

    errors.add(:file, "is larger than 30 MB") if file.byte_size > MAX_SIZE
  end
end
