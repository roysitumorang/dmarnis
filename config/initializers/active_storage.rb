# A file in the trash isn't served any more, although it can still be restored.
module HideTrashedFiles
  extend ActiveSupport::Concern

  included do
    before_action do
      head :not_found if @blob && Asset.trashed.joins(:file_attachment).exists?(active_storage_attachments: { blob_id: @blob.id })
    end
  end
end

Rails.application.config.to_prepare do
  [ ActiveStorage::Blobs, ActiveStorage::Representations ].each do |area|
    [ area::ProxyController, area::RedirectController ].each { |controller| controller.include(HideTrashedFiles) }
  end
end
