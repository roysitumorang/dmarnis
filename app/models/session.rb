class Session < ApplicationRecord
  LIFETIME = 2.weeks

  belongs_to :user
  scope :active, -> { where(created_at: LIFETIME.ago..) }
end
