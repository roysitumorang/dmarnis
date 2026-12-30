class Tag < ApplicationRecord
  has_many :taggings, dependent: :destroy
  validates :name, presence: true, uniqueness: true

  # "a, b c" => ["a", "b c"]    'a "b c"' => ["a", "b c"]
  def self.parse(list)
    return list.map(&:to_s) if list.is_a?(Array)

    text = list.to_s
    names =
      if text.include?(",")
        text.split(",").map { |name| name.delete('"') }
      else
        text.scan(/"([^"]*)"|([^\s"]+)/).map(&:compact).flatten
      end
    names.map { |name| name.downcase.delete(":/").squish }.reject(&:blank?).uniq
  end

  def self.find_or_create_all(list)
    names = parse(list)
    return none if names.empty?

    insert_all(names.map { |name| { name: } }, unique_by: :name)
    where(name: names).to_a
  end

  def to_s = name
  def to_param = name
  def to_liquid = name
end
