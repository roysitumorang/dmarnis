module Taggable
  extend ActiveSupport::Concern

  included do
    has_many :taggings, as: :taggable, dependent: :destroy
    has_many :tags, -> { order(:name) }, through: :taggings
    after_save :save_tag_list

    scope :tagged_with, ->(names) {
      where(id: Tagging.joins(:tag).where(taggable_type: base_class.name, tags: { name: Tag.parse(names) }).select(:taggable_id))
    }
  end

  attr_writer :tag_list

  def tag_list
    @tag_list || tags.map { |tag| tag.name.include?(",") ? %("#{tag.name}") : tag.name }.join(", ")
  end

  private

  def save_tag_list
    return if @tag_list.nil?

    self.tags = Tag.find_or_create_all(@tag_list)
    @tag_list = nil
  end
end
