# Drops are the only objects templates can see. `record` is for our own filters
# and is hidden from templates.
class BaseDrop < Liquid::Drop
  attr_reader :record

  def self.invokable?(name) = name.to_s != "record" && super

  def self.exposes(*names)
    names.each { |name| define_method(name) { record.public_send(name) } }
  end

  # Times are shown in the site's time zone.
  def self.exposes_times(*names)
    names.each { |name| define_method(name) { record.public_send(name)&.in_time_zone(site.timezone) } }
  end

  def initialize(record)
    @record = record
  end

  def id = record.id
  def ==(other) = other.is_a?(BaseDrop) && other.record == record
  alias eql? ==
  def hash = record.hash

  private

  def site = @context.registers[:site]
  def escape(value) = ERB::Util.html_escape(value).to_s
end
