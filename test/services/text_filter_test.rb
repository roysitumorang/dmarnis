require "test_helper"

class TextFilterTest < ActiveSupport::TestCase
  test "renders each format" do
    assert_equal "<p>a <strong>b</strong></p>", TextFilter.render("a *b*", "textile")
    assert_equal "<p>a <em>b</em></p>", TextFilter.render("a *b*", "markdown")
    assert_equal "<b>a</b>", TextFilter.render("<b>a</b>", "html")
    assert_equal "", TextFilter.render(nil, "textile")
  end

  test "code blocks are highlighted and left alone by the markup" do
    html = TextFilter.render(%(before\n\n<filter:code lang="ruby">\nputs "*not bold*" # <b>\n</filter:code>\n\nafter), "textile")
    assert_includes html, %(<pre class="highlight">)
    assert_includes html, "*not bold*"
    assert_includes html, "&lt;b&gt;"
    assert_no_match(/dmarniscode/, html)
  end

  test "visitors can't inject markup in any format" do
    nasty = %(<script>alert(1)</script><img src=x onerror=alert(1)> <a href="javascript:alert(1)">x</a> "y":javascript:alert(1) [z](javascript:alert(1)))
    TextFilter.keys.each do |filter|
      html = TextFilter.render_untrusted(nasty, filter)
      document = Nokogiri::HTML5.fragment(html)
      assert_empty document.css("script, img, [onerror]"), filter
      assert_empty document.css("a").filter_map { |a| a["href"] }.grep(/javascript/i), filter
    end
    assert_includes TextFilter.render_untrusted("[a](https://example.com)", "markdown"), 'rel="nofollow ugc"'
  end
end
