# Maps an old path to a new one, or denies it when the target is blank.
#
#   old/page      -> /new/page
#   archive/*     -> /blog/$1      "*" matches anything
#   people/?/bio  -> /about/$1     "?" matches one path segment
# Automatic ones are made when a public article's address changes. They also cover
# the addresses below it, such as its comment feed.
class Redirect < ApplicationRecord
  include Trashable

  belongs_to :site, touch: true

  normalizes :source, with: ->(value) { value.strip.sub(%r{\Ahttps?://[^/]+}, "").delete_prefix("/").chomp("/") }
  normalizes :target, with: ->(value) { value.strip.presence }

  validates :source, presence: true, uniqueness: { scope: :site_id, conditions: -> { kept } }
  validates :target, format: { with: %r{\A(/(?!/)|https?://)}, message: "must start with / or http(s)://" }, allow_nil: true

  scope :automatic, -> { where(automatic: true) }
  scope :manual, -> { where(automatic: false) }

  # Records that an article moved, without ever creating a chain or a loop.
  def self.moved(site, old_path, new_path)
    return if old_path == new_path

    old_source, new_source = old_path.delete_prefix("/"), new_path.delete_prefix("/")
    redirects = site.redirects
    redirects.automatic.where(source: new_source).delete_all
    redirects.where(target: old_path).where.not(source: new_source).update_all(target: new_path)
    return if redirects.manual.exists?(source: old_source)

    redirects.find_or_initialize_by(source: old_source).update!(target: new_path, automatic: true)
  end

  def self.resolve(site, path)
    resolve_manual(site, path) || resolve_automatic(site, path)
  end

  # There can be many of these, so they're looked up by index instead of tried in turn.
  def self.resolve_automatic(site, path)
    segments = path.split("/")
    prefixes = segments.size.downto([ segments.size - 2, 1 ].max).map { |length| segments.first(length).join("/") }
    redirect = site.redirects.automatic.where(source: prefixes).max_by { |candidate| candidate.source.length } or return
    [ :redirect, redirect.target + path.delete_prefix(redirect.source) ]
  end
  private_class_method :resolve_automatic

  def self.resolve_manual(site, path)
    site.redirects.manual.order(:id).each do |redirect|
      match = redirect.pattern.match(path) or next
      return redirect.target ? [ :redirect, redirect.destination(match) ] : [ :denied ]
    end
    nil
  end

  private_class_method :resolve_manual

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
