class AssetDrop < BaseDrop
  exposes :content_type, :filename, :title, :width, :height

  def size = record.byte_size
  def path = Rails.application.routes.url_helpers.rails_storage_proxy_path(record.file, only_path: true)
  def tags = record.tags.map(&:name)

  %w[image movie audio pdf other].each { |kind| define_method(:"is_#{kind}") { record.kind == kind } }
end
