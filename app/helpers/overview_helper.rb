module OverviewHelper
  def event_summary(event)
    verb = { "publish" => "created", "edit" => "edited", "comment" => "commented on" }.fetch(event.mode)
    "#{event.actor} #{verb} #{event.title}"
  end
end
