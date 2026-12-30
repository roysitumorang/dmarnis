module ApplicationHelper
  def flash_messages
    safe_join(flash.map { |type, message| tag.p(message, class: "flash flash-#{type}", role: "status") })
  end

  def errors_for(record)
    return if record.errors.empty?

    tag.div(class: "flash flash-alert", role: "alert") do
      record.errors.one? ? record.errors.full_messages.first : tag.ul(safe_join(record.errors.full_messages.map { |m| tag.li(m) }))
    end
  end
end
