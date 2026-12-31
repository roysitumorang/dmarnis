# Turns what an author typed into HTML.
#
# <filter:code lang="ruby">...</filter:code> blocks are highlighted first and
# swapped back in afterwards, so the markup language never touches the code.
class TextFilter
  FILTERS = {
    "textile" => [ "Textile", ->(text) { RedCloth.new(text).to_html } ],
    "markdown" => [ "Markdown", ->(text) { Kramdown::Document.new(text, auto_ids: false, syntax_highlighter: nil).to_html } ],
    "html" => [ "Plain HTML", ->(text) { text } ]
  }.freeze

  CODE = %r{<(?:filter|macro):code(?:\s+lang="(?<lang>[^"]*)")?\s*>\r?\n?(?<code>.*?)</(?:filter|macro):code>}m

  ALLOWED_TAGS = %w[a abbr b blockquote br cite code del div em i ins li ol p pre q span strong sub sup ul].freeze
  ALLOWED_ATTRIBUTES = %w[href title class].freeze

  class << self
    def keys = FILTERS.keys
    def options = FILTERS.map { |key, (label, _)| [ label, key ] }

    def render(text, filter)
      return "" if text.blank?

      blocks = {}
      prepared = text.gsub(CODE) do
        token = "dmarniscode#{SecureRandom.hex(8)}"
        blocks[token] = highlight($~[:code], $~[:lang])
        "\n\n#{token}\n\n"
      end
      html = FILTERS.fetch(filter).last.call(prepared)
      blocks.each { |token, code| html = html.sub(%r{<p>\s*#{token}\s*</p>|#{token}}) { code } }
      html.strip
    end

    # For visitors' comments: raw HTML is never trusted.
    def render_untrusted(text, filter)
      filter = "markdown" if filter == "html"
      Rails::HTML5::SafeListSanitizer.new.sanitize(render(text, filter), tags: ALLOWED_TAGS, attributes: ALLOWED_ATTRIBUTES)
                                         .gsub("<a ", '<a rel="nofollow ugc" ')
    end

    private

    def highlight(code, lang)
      lexer = Rouge::Lexer.find(lang.to_s.downcase) || Rouge::Lexers::PlainText
      %(<pre class="highlight"><code>#{Rouge::Formatters::HTML.new.format(lexer.new.lex(code.chomp))}</code></pre>)
    end
  end
end
