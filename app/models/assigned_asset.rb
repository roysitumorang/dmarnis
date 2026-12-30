class AssignedAsset < ApplicationRecord
  belongs_to :article
  belongs_to :asset
  validates :asset_id, uniqueness: { scope: :article_id }
  validate :same_site
  before_create { self.position = (self.class.where(article_id:).maximum(:position) || -1) + 1 }

  private

  def same_site
    errors.add(:asset, "belongs to another site") if article && asset && article.site_id != asset.site_id
  end
end
