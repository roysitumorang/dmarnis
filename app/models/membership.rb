class Membership < ApplicationRecord
  belongs_to :site
  belongs_to :user
  validates :user_id, uniqueness: { scope: :site_id }
end
