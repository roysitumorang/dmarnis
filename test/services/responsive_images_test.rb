require "test_helper"

class ResponsiveImagesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
  end

  test "an uploaded picture gets smaller WebP copies that work" do
    asset = picture(1200, 800)
    article = nil
    perform_enqueued_jobs { article = create_article(@site, @ann, body: "![Door](#{path(asset)})\n\n![Door](#{path(asset)})") }
    first, second = Nokogiri::HTML5.fragment(article.body_html).css("img")

    assert_equal %w[480w 960w 1200w], widths(first)
    assert_equal [ path(asset), "Door", "1200", "800" ], %w[src alt width height].map { |name| first[name] }
    assert_equal [ nil, "lazy" ], [ first["loading"], second["loading"] ]

    assert_equal 3, asset.file.blob.variant_records.count
    small = asset.file.blob.variant_records.map { |record| Vips::Image.new_from_buffer(record.image.download, "") }.min_by(&:width)
    assert_equal [ 480, 320, "webpload_buffer" ], [ small.width, small.height, small.get("vips-loader") ]
  end

  test "small pictures keep their size and huge ones stop at the largest width" do
    assert_equal %w[300w], widths(image_in(picture(300, 200)))
    assert_equal %w[480w 960w 1440w 1920w], widths(image_in(picture(3000, 100)))
  end

  test "everything else is left exactly as written" do
    gif = @site.assets.create!(file: { io: StringIO.new("GIF89a"), filename: "a.gif", content_type: "image/gif" })
    [ %(<img src="/images/a.png">), %(<img src="https://example.com/x.jpg" >), %(<img src="#{path(gif)}">), "<img>", "<p>a & b <br></p>",
      %(<img src="/rails/active_storage/blobs/proxy/forged/x.png">), %(<img src="#{path(picture(600, 400))}" srcset="mine 1x">) ].each do |html|
      assert_equal html, ResponsiveImages.process(html)
    end
  end

  test "an author's own size and alt text survive" do
    image = Nokogiri::HTML5.fragment(ResponsiveImages.process(%(<img alt="a &quot;b&quot;" width="200" src="#{path(picture(600, 400))}">))).at_css("img")
    assert_equal [ %(a "b"), "200", nil, nil ], %w[alt width height style].map { |name| image[name] }
  end

  test "older articles can be rebuilt without a new revision" do
    article = create_article(@site, @ann, body: "![](#{path(picture(600, 400))})")
    article.update_columns(body_html: "<p>old</p>")
    assert_no_difference(-> { article.versions.count }) { article.rerender! }
    assert_match "srcset", article.reload.body_html
  end

  test "templates can show an asset" do
    site = @site
    asset = picture(600, 400)
    html = Liquid::Template.parse("{{ asset | asset_image: '<b>' }}", environment: LiquidSupport.environment)
                           .render({ "asset" => asset.to_liquid }, registers: { site: })
    assert_equal "<b>", Nokogiri::HTML5.fragment(html).at_css("img")["alt"]
    assert_match "srcset", html
  end

  private

  def picture(width, height)
    data = Vips::Image.black(width, height, bands: 3).write_to_buffer(".png")
    @site.assets.create!(user: @ann, file: { io: StringIO.new(data), filename: "p#{width}.png", content_type: "image/png" })
  end

  def path(asset) = Rails.application.routes.url_helpers.rails_storage_proxy_path(asset.file, only_path: true)
  def image_in(asset) = Nokogiri::HTML5.fragment(ResponsiveImages.process(%(<img src="#{path(asset)}">))).at_css("img")
  def widths(image) = image["srcset"].split(", ").map { |source| source.split.last }
end
