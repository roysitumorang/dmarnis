# Gives uploaded pictures in an article WebP copies in several widths, so a phone
# doesn't download the original. Works on the finished HTML when an article is
# saved; pages pay nothing for it. Only <img> tags showing our own uploads change.
class ResponsiveImages
  WIDTHS = [ 480, 960, 1440, 1920 ].freeze
  # Not GIF, which may be animated, nor SVG, which already scales.
  TYPES = %w[image/jpeg image/png image/webp].freeze
  SIZES = "(max-width: 48rem) 100vw, 48rem"
  UPLOAD = %r{/rails/active_storage/blobs/(?:proxy/|redirect/)?(?<id>[^/"']+)/}
  TAG = /<img\b[^>]*>/i

  class << self
    def process(html)
      first = true
      html.gsub(TAG) do |tag|
        image = Nokogiri::HTML5.fragment(tag).at_css("img")
        blob = blob_for(image)
        next tag if blob.nil? || image["srcset"]

        describe(image, blob, lazy: !first)
        first = false
        image.to_html
      end
    end

    # A complete tag for templates and previews.
    def tag(blob, alt: "")
      image = Nokogiri::HTML5.fragment("<img>").at_css("img")
      image["src"] = path(blob)
      image["alt"] = alt
      describe(image, blob, lazy: true) if resizable?(blob)
      image.to_html
    end

    def blobs_in(html) = html.to_s.scan(TAG).filter_map { |tag| blob_for(Nokogiri::HTML5.fragment(tag).at_css("img")) }.uniq
    def variants(blob) = widths(blob).to_h { |width| [ width, variant(blob, width) ] }

    private

    def describe(image, blob, lazy:)
      sources = variants(blob)
      return if sources.empty?

      image["srcset"] = sources.map { |width, variant| "#{path(variant)} #{width}w" }.join(", ")
      image["sizes"] ||= lazy ? "auto, #{SIZES}" : SIZES
      # The size reserves space while loading; height:auto keeps the shape in any theme.
      unless image["width"] || image["height"] || image["style"]
        image["width"], image["height"] = blob.metadata.values_at("width", "height").map(&:to_s)
        image["style"] = "height:auto"
      end
      image["loading"] ||= "lazy" if lazy
      image["decoding"] ||= "async"
    end

    def blob_for(image)
      id = image && image["src"].to_s[UPLOAD, :id] or return
      blob = ActiveStorage::Blob.find_signed(id)
      blob if blob && resizable?(blob)
    end

    def resizable?(blob)
      return false unless TYPES.include?(blob.content_type)

      blob.analyze unless blob.analyzed?
      blob.metadata["width"].to_i.positive?
    rescue ActiveStorage::FileNotFoundError
      false
    end

    # Never wider than the original, but always at least one WebP copy.
    def widths(blob)
      original = blob.metadata["width"].to_i
      smaller = WIDTHS.select { |width| width < original }
      original <= WIDTHS.last ? smaller + [ original ] : smaller
    end

    # Removing metadata also removes the place a photo was taken.
    def variant(blob, width)
      blob.variant(resize_to_limit: [ width, nil ], format: :webp, saver: { quality: 78, strip: true })
    end

    def path(file) = Rails.application.routes.url_helpers.rails_storage_proxy_path(file, only_path: true)
  end
end
