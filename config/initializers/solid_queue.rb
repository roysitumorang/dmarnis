# Solid Queue asks for the highest id when it empties a queue, and PostgreSQL has
# no max() for UUIDs. UUID v7 ids sort by time, so the last one is the highest.
module HighestUuid
  def maximum(column) = column == :id ? order(id: :desc).pick(:id) : super
end

Rails.application.config.to_prepare { SolidQueue::Execution.singleton_class.prepend(HighestUuid) }
