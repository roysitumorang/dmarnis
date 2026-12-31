class AssignedSection < ApplicationRecord
  belongs_to :article
  belongs_to :section
  validates :section_id, uniqueness: { scope: :article_id }
  before_create { self.position = (self.class.where(section_id:).maximum(:position) || -1) + 1 }
end
