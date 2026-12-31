# Makes the copies ahead of the first visitor. If this never runs, they are made
# on demand instead.
class PrepareImagesJob < ApplicationJob
  discard_on ActiveStorage::FileNotFoundError

  def perform(blob) = ResponsiveImages.variants(blob).each_value(&:processed)
end
