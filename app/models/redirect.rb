# Maps an old path to a new one, or denies it when the target is blank.
#
#   old/page      -> /new/page
#   archive/*     -> /blog/$1      "*" matches anything
#   people/?/bio  -> /about/$1     "?" matches one path segment
class Redirect < ApplicationRecord
  belongs_to :site, touch: true

  normalizes :source, with: ->(value) { value.strip.sub(%r{\Ahttps?://[^/]+}, "").delete_prefix("/").chomp("/") }
  normalizes :target, with: ->(value) { value.strip.presence }

  validates :source, presence: true, uniqueness: { scope: :site_id }
  validates :target, format: { with: %r{\A(/(?!/)|https?://)}, message: "must start with / or http(s)://" }, allow_nil: true

  def self.resolve(site, path)
    site.redirects.order(:id).each do |redirect|
      match = redirect.pattern.match(path) or next
      return redirect.target ? [ :redirect, redirect.destination(match) ] : [ :denied ]
    end
    nil
  end

  def deny? = target.nil?

  def pattern
    escaped = Regexp.escape(source).gsub('\*', "(.*)").gsub('\?', "([^/]+)")
    Regexp.new("\\A#{escaped}\\z")
  end

  # Collapsing repeated slashes also stops a captured value from producing a
  # "//other-host" destination.
  def destination(match)
    url = target.gsub(/\$(\d+)/) { match[$1.to_i].to_s }
    url.gsub(%r{(?<!:)/{2,}}, "/").then { |result| result.length > 1 ? result.chomp("/") : result }
  end
end
